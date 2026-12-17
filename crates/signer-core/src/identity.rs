use super::*;
use apple_codesign::cryptography::InMemoryPrivateKey;
use openssl::{
    asn1::Asn1Time,
    nid::Nid,
    pkcs12::Pkcs12,
    pkcs7::{Pkcs7, Pkcs7Flags},
    stack::Stack,
    x509::{store::X509StoreBuilder, X509},
};
use std::time::{SystemTime, UNIX_EPOCH};
use x509_certificate::CapturedX509Certificate;

pub struct Identity {
    pub key: InMemoryPrivateKey,
    pub cert: CapturedX509Certificate,
    der: Vec<u8>,
    pub meta: J,
}
fn small(path: &str) -> R<Vec<u8>> {
    if fs::metadata(path)?.len() > 16 * 1024 * 1024 {
        return Err("Файл больше 16 МБ".into());
    }
    Ok(fs::read(path)?)
}
pub fn identity(path: &str, password: &str) -> R<Identity> {
    if password.contains('\0') {
        return Err("Недопустимый пароль".into());
    }
    let pfx = Pkcs12::from_der(&small(path)?)?;
    let parsed = match pfx.parse2(password) {
        Ok(v) => v,
        Err(_) => {
            let _default = openssl::provider::Provider::try_load(None, "default", true)?;
            let _legacy = openssl::provider::Provider::try_load(None, "legacy", true).ok();
            pfx.parse2(password)
                .map_err(|_| "Проверьте пароль и формат P12")?
        }
    };
    let leaf = parsed.cert.ok_or("В P12 нет сертификата")?;
    let key = parsed.pkey.ok_or("В P12 нет закрытого ключа")?;
    if !leaf.public_key()?.public_eq(&key) {
        return Err("Ключ не соответствует сертификату".into());
    }
    let field = |id| {
        leaf.subject_name()
            .entries_by_nid(id)
            .next()
            .and_then(|e| e.data().to_string().ok())
            .unwrap_or_default()
    };
    let epoch = Asn1Time::from_unix(0)?;
    let stamp = |t: &openssl::asn1::Asn1TimeRef| -> R<i64> {
        let d = epoch.diff(t)?;
        Ok(d.days as i64 * 86400 + d.secs as i64)
    };
    let der = leaf.to_der()?;
    let meta = json!({"name":field(Nid::COMMONNAME),"team":field(Nid::ORGANIZATIONALUNITNAME),
 "start":stamp(leaf.not_before())?,"end":stamp(leaf.not_after())?});
    Ok(Identity {
        cert: CapturedX509Certificate::from_der(der.clone())?,
        der,
        key: InMemoryPrivateKey::from_pkcs8_der(key.private_key_to_pkcs8()?)?,
        meta,
    })
}
pub struct Profile {
    pub raw: Vec<u8>,
    pub meta: J,
    dict: plist::Dictionary,
}
pub fn profile(path: &str) -> R<Profile> {
    let raw = small(path)?;
    let mut xml = vec![];
    // Integrity of the CMS envelope. Apple trust and revocation are evaluated by iOS.
    Pkcs7::from_der(&raw)?.verify(
        Stack::<X509>::new()?.as_ref(),
        &X509StoreBuilder::new()?.build(),
        None,
        Some(&mut xml),
        Pkcs7Flags::BINARY | Pkcs7Flags::NOVERIFY,
    )?;
    let dict = P::from_reader(Cursor::new(xml))?
        .into_dictionary()
        .ok_or("Нет словаря профиля")?;
    let first = |k: &str| {
        dict.get(k)
            .and_then(P::as_array)
            .and_then(|v| v.first())
            .and_then(P::as_string)
            .ok_or("Нет Team ID или префикса")
    };
    let stamp = |k: &str| -> R<u64> {
        let t: SystemTime = dict
            .get(k)
            .and_then(P::as_date)
            .ok_or("Нет даты профиля")?
            .into();
        Ok(t.duration_since(UNIX_EPOCH)?.as_secs())
    };
    let ent = dict.get("Entitlements").ok_or("Нет прав профиля")?;
    let id = field(ent, "application-identifier")?;
    let devices: Vec<_> = dict
        .get("ProvisionedDevices")
        .and_then(P::as_array)
        .into_iter()
        .flatten()
        .filter_map(P::as_string)
        .collect();
    let meta = json!({"name":dict.get("Name").and_then(P::as_string).unwrap_or("Профиль"),"team":first("TeamIdentifier")?,
 "prefix":first("ApplicationIdentifierPrefix")?,"bundle":id,"start":stamp("CreationDate")?,"end":stamp("ExpirationDate")?,
 "devices":devices,"all":dict.get("ProvisionsAllDevices").and_then(P::as_boolean).unwrap_or(false),"rights":xml_string(ent)?});
    Ok(Profile { raw, dict, meta })
}
fn permits(pattern: &str, id: &str) -> bool {
    pattern == id || pattern.strip_suffix('*').is_some_and(|s| id.starts_with(s))
}
impl Profile {
    pub fn authorize(&self, key: &Identity, id: &str) -> R<String> {
        let now = SystemTime::now().duration_since(UNIX_EPOCH)?.as_secs();
        for m in [&self.meta, &key.meta] {
            if now < m["start"].as_u64().unwrap_or(0) || now >= m["end"].as_u64().unwrap_or(0) {
                return Err("Проверьте сроки сертификата и профиля".into());
            }
        }
        if self.meta["team"] != key.meta["team"]
            || !self
                .dict
                .get("DeveloperCertificates")
                .and_then(P::as_array)
                .ok_or("Нет сертификатов профиля")?
                .iter()
                .any(|v| v.as_data() == Some(&key.der[..]))
        {
            return Err("Сертификат не соответствует профилю".into());
        }
        if self.meta["all"] != true && self.meta["devices"].as_array().is_none_or(Vec::is_empty) {
            return Err("В профиле нет устройств для прямой установки".into());
        }
        let app = format!("{}.{}", get(&self.meta, "prefix")?, id);
        if !permits(get(&self.meta, "bundle")?, &app) {
            return Err("Bundle ID не разрешён профилем".into());
        }
        let allowed = self.dict["Entitlements"]
            .as_dictionary()
            .ok_or("Неверные права")?;
        let mut rights = plist::Dictionary::new();
        rights.insert("application-identifier".into(), P::String(app.clone()));
        for k in ["com.apple.developer.team-identifier", "get-task-allow"] {
            if let Some(v) = allowed.get(k) {
                rights.insert(k.into(), v.clone());
            }
        }
        if allowed
            .get("keychain-access-groups")
            .and_then(P::as_array)
            .is_some_and(|a| a.iter().filter_map(P::as_string).any(|p| permits(p, &app)))
        {
            rights.insert(
                "keychain-access-groups".into(),
                P::Array(vec![P::String(app)]),
            );
        }
        xml_string(&P::Dictionary(rights))
    }
}
#[test]
fn patterns() {
    assert!(permits("A.com.example.*", "A.com.example.demo"));
    assert!(!permits("A.com.example.*", "A.com.example2.demo"));
    assert!(!permits("A.demo", "B.demo"));
}
