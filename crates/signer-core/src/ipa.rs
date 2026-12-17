use super::*;
use apple_codesign::{MachFile, SettingsScope, SigningSettings, UnifiedSigner};
use goblin::mach::load_command::CommandVariant;
use std::{
    fs::File,
    io::{self, Read},
    os::unix::fs::PermissionsExt,
    path::PathBuf,
};
use zip::{write::SimpleFileOptions, ZipArchive, ZipWriter};

fn checked(name: &str) -> R<&str> {
    if name.is_empty()
        || name.contains(['\\', '\0', ':'])
        || name.split('/').count() > 48
        || name.split('/').any(|p| matches!(p, "" | "." | ".."))
    {
        return Err("Недопустимый путь в архиве".into());
    }
    Ok(name)
}
fn leaf(s: &str) -> R<&str> {
    if checked(s)?.contains('/') {
        return Err("Ожидалось имя файла".into());
    }
    Ok(s)
}
fn unpack(src: &Path, root: &Path) -> R<PathBuf> {
    let mut zip = ZipArchive::new(File::open(src)?)?;
    if zip.len() > 50000 {
        return Err("Слишком много файлов".into());
    }
    let mut left = 4u64 << 30;
    let mut app = None;
    for i in 0..zip.len() {
        let mut f = zip.by_index(i)?;
        if !f.name().starts_with("Payload/") {
            continue;
        }
        let name = checked(f.name().trim_end_matches('/'))?;
        if f.is_symlink() {
            return Err("Символьные ссылки не поддерживаются".into());
        }
        let path = root.join(name);
        if f.is_dir() {
            fs::create_dir_all(path)?;
            continue;
        }
        if name.split('/').count() == 3 && name.ends_with(".app/Info.plist") {
            if app.is_some() {
                return Err("Несколько приложений в Payload".into());
            }
            app = path.parent().map(Path::to_owned);
        }
        let size = f.size();
        if size > left || size > 1024 * 1024 * 1024 {
            return Err("Превышен лимит распаковки".into());
        }
        left -= size;
        fs::create_dir_all(path.parent().ok_or("Нет папки")?)?;
        let mut out = File::create_new(&path)?;
        if io::copy(&mut f.by_ref().take(size + 1), &mut out)? != size {
            return Err("Ошибка размера ZIP".into());
        }
        if f.unix_mode().unwrap_or(0) & 0o111 != 0 {
            out.set_permissions(fs::Permissions::from_mode(0o755))?
        }
    }
    app.ok_or_else(|| "Нет Payload/*.app/Info.plist".into())
}
fn files(dir: &Path, out: &mut Vec<PathBuf>) -> R<()> {
    for entry in fs::read_dir(dir)? {
        let e = entry?;
        let p = e.path();
        if e.file_type()?.is_dir() {
            files(&p, out)?
        } else if e.file_type()?.is_file() {
            out.push(p)
        } else {
            return Err("Необычный тип файла".into());
        }
    }
    Ok(())
}
fn pack(root: &Path, app: &Path, dst: &Path) -> R<()> {
    let mut paths = vec![];
    files(app, &mut paths)?;
    paths.sort();
    let mut tmp = tempfile::NamedTempFile::new_in(dst.parent().ok_or("Нет папки назначения")?)?;
    let mut zip = ZipWriter::new(tmp.as_file_mut());
    for p in paths {
        let mode = if p.metadata()?.permissions().mode() & 0o111 != 0 {
            0o755
        } else {
            0o644
        };
        zip.start_file(
            p.strip_prefix(root)?.to_str().ok_or("Ошибка пути")?,
            SimpleFileOptions::default().unix_permissions(mode),
        )?;
        io::copy(&mut File::open(p)?, &mut zip)?;
    }
    zip.finish()?.sync_all()?;
    tmp.persist_noclobber(dst)?;
    Ok(())
}
fn icon(app: &Path, info: &P, dst: &Path) -> R<()> {
    let legacy = info
        .as_dictionary()
        .and_then(|d| d.get("CFBundleIconFiles"));
    let names = info
        .as_dictionary()
        .and_then(|d| d.get("CFBundleIcons"))
        .and_then(P::as_dictionary)
        .and_then(|d| d.get("CFBundlePrimaryIcon"))
        .and_then(P::as_dictionary)
        .and_then(|d| d.get("CFBundleIconFiles"))
        .or(legacy)
        .and_then(P::as_array);
    let mut best = 0;
    for e in fs::read_dir(app)? {
        let e = e?;
        let n = e.file_name().to_string_lossy().to_string();
        if !n.ends_with(".png") || !e.file_type()?.is_file() {
            continue;
        }
        if n.starts_with("AppIcon")
            || names.is_some_and(|v| {
                v.iter()
                    .filter_map(P::as_string)
                    .any(|s| n.starts_with(s.trim_end_matches(".png")))
            })
        {
            let size = e.metadata()?.len();
            if size > best && size < 4_000_000 {
                fs::copy(e.path(), dst)?;
                best = size
            }
        }
    }
    Ok(())
}
fn inspect(exe: &Path, sign: bool) -> R<String> {
    if exe.metadata()?.len() > 128 * 1024 * 1024 {
        return Err("Исполняемый файл больше 128 МБ".into());
    }
    let data = fs::read(exe)?;
    let mach = MachFile::parse(&data)?;
    let mut arch = vec![];
    for m in mach.iter_macho() {
        let h = &m.macho.header;
        arch.push(match h.cputype {
            0x100000c if h.cpusubtype & 255 == 2 => "arm64e",
            0x100000c => "arm64",
            12 => "arm",
            0x1000007 => "x86_64",
            _ => "другая",
        });
        if sign
            && m.macho.load_commands.iter().any(|c| match &c.command {
                CommandVariant::EncryptionInfo32(v) => v.cryptid != 0,
                CommandVariant::EncryptionInfo64(v) => v.cryptid != 0,
                _ => false,
            })
        {
            return Err("Нужна незашифрованная сборка приложения".into());
        }
    }
    if sign && !arch.iter().any(|s| s.starts_with("arm64")) {
        return Err("Нет архитектуры arm64".into());
    }
    Ok(arch.join(", "))
}
fn check_signature(exe: &Path, certificate: &[u8], main: bool) -> R<()> {
    use openssl::{
        pkcs7::{Pkcs7, Pkcs7Flags},
        stack::Stack,
        x509::{store::X509StoreBuilder, X509},
    };
    let mut trusted = Stack::new()?;
    trusted.push(X509::from_der(certificate)?)?;
    let store = X509StoreBuilder::new()?.build();
    let bytes = fs::read(exe)?;
    for m in MachFile::parse(&bytes)?.iter_macho() {
        let sig = m.code_signature()?.ok_or("Нет подписи")?;
        if main && sig.entitlements_der()?.is_none() {
            return Err("Нет CMS или DER-прав".into());
        }
        let dir = sig
            .find_slot(apple_codesign::CodeSigningSlot::CodeDirectory)
            .ok_or("Нет CodeDirectory")?;
        let cms = Pkcs7::from_der(sig.signature_data()?.ok_or("Нет CMS")?)?;
        cms.verify(
            &trusted,
            &store,
            Some(dir.data),
            None,
            Pkcs7Flags::BINARY | Pkcs7Flags::NOVERIFY | Pkcs7Flags::NOINTERN,
        )?;
        if let Some(err) = apple_codesign::verify_macho(m).first() {
            return Err(format!("Проверка Mach-O — {err}").into());
        }
    }
    Ok(())
}
fn valid_id(id: &str) -> bool {
    id.len() <= 255
        && id
            .split('.')
            .all(|s| !s.is_empty() && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-'))
}
pub fn process(req: &J, password: Option<&str>) -> R<J> {
    step(1, "Открытие архива");
    let src = Path::new(get(req, "path")?);
    let tmp = tempfile::tempdir_in(src.parent().ok_or("Нет папки проекта")?)?;
    step(8, "Распаковка Payload");
    let app = unpack(src, tmp.path())?;
    let plist = app.join("Info.plist");
    if plist.metadata()?.len() > 4 * 1024 * 1024 {
        return Err("Слишком большой Info.plist".into());
    }
    let mut info = P::from_file(&plist)?;
    let exe_name = leaf(field(&info, "CFBundleExecutable")?)?;
    let exe = app.join(exe_name);
    let id = field(&info, "CFBundleIdentifier")?;
    let arch = inspect(&exe, password.is_some())?;
    let mut meta = json!({"name":field(&info,"CFBundleDisplayName").or_else(|_|field(&info,"CFBundleName")).unwrap_or(exe_name),
 "bundle":id,"version":field(&info,"CFBundleShortVersionString").unwrap_or("1.0"),"build":field(&info,"CFBundleVersion").unwrap_or("—"),"exe":exe_name,"arch":arch,"size":src.metadata()?.len()});
    let Some(password) = password else {
        icon(&app, &info, Path::new(get(req, "icon")?))?;
        return Ok(meta);
    };
    step(25, "Проверка сертификата, профиля и Bundle ID");
    let key = identity::identity(get(req, "cert")?, password)?;
    let profile = identity::profile(get(req, "profile")?)?;
    let new = req["bundle"]
        .as_str()
        .filter(|s| !s.is_empty())
        .unwrap_or(id)
        .to_owned();
    if !valid_id(&new) {
        return Err("Некорректный Bundle ID".into());
    }
    let rights = profile.authorize(&key, &new)?;
    let mut paths = vec![];
    files(&app, &mut paths)?;
    let mut nested = vec![];
    for p in paths {
        if p.extension().is_some_and(|s| s == "dylib") {
            inspect(&p, true)?;
            nested.push(p.clone());
        }
        if p != plist && p.ends_with("Info.plist") {
            let parent = p.parent().ok_or("Ошибка структуры")?;
            if matches!(
                parent.extension().and_then(|s| s.to_str()),
                Some("app" | "appex" | "xpc")
            ) {
                return Err("Для вложенных приложений и расширений нужны отдельные профили".into());
            }
            if parent.extension().is_some_and(|s| s == "framework") {
                if p.metadata()?.len() > 4 * 1024 * 1024 {
                    return Err("Слишком большой Info.plist фреймворка".into());
                }
                let fw = P::from_file(&p)?;
                let binary = parent.join(leaf(field(&fw, "CFBundleExecutable")?)?);
                inspect(&binary, true)?;
                fs::set_permissions(&binary, fs::Permissions::from_mode(0o755))?;
                nested.push(binary);
            }
        }
    }
    if new != id {
        info.as_dictionary_mut()
            .unwrap()
            .insert("CFBundleIdentifier".into(), P::String(new.clone()));
        info.to_file_binary(&plist)?;
        meta["bundle"] = json!(new);
    }
    step(39, "Встраивание профиля и настройка прав");
    fs::write(app.join("embedded.mobileprovision"), &profile.raw)?;
    fs::set_permissions(&exe, fs::Permissions::from_mode(0o755))?;
    let sig = app.join("_CodeSignature");
    if sig.exists() {
        fs::remove_dir_all(sig)?
    }
    let mut settings = SigningSettings::default();
    settings.set_signing_key(&key.key, key.cert.clone());
    settings.chain_apple_certificates();
    settings.set_team_id(get(&profile.meta, "team")?);
    settings.set_entitlements_xml(SettingsScope::Main, rights)?;
    step(50, "Подпись компонентов, CodeResources и Mach-O с CMS");
    UnifiedSigner::new(settings).sign_path_in_place(&app)?;
    step(77, "Проверка подписи и хешей Mach-O");
    check_signature(&exe, key.cert.constructed_data(), true)?;
    for binary in nested {
        check_signature(&binary, key.cert.constructed_data(), false)?;
    }
    if !app.join("_CodeSignature/CodeResources").is_file() {
        return Err("Нет CodeResources".into());
    }
    step(86, "Упаковка нового IPA");
    let dst = Path::new(get(req, "output")?);
    pack(tmp.path(), &app, dst)?;
    meta["size"] = json!(dst.metadata()?.len());
    step(100, "IPA сохранён");
    Ok(meta)
}
#[test]
fn paths() {
    for v in ["/tmp", "a/../b", "x//y", "..", "a\\b"] {
        assert!(checked(v).is_err())
    }
    assert!(leaf("../x").is_err());
    assert!(valid_id("org.example.App"));
    assert!(!valid_id("org..app"));
}
