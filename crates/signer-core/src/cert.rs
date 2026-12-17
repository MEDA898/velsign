use serde::Serialize;
use x509_parser::prelude::*;

#[derive(Serialize, Default)]
pub struct CertInfo {
    pub ok: bool,
    pub error: String,
    pub common_name: String,
    pub team_id: String,
    pub not_before: String,
    pub not_after: String,
    pub serial: String,
    pub subject: String,
    pub issuer: String,
}

fn extract_team_id(cn: &str) -> String {
    if let Some(lp) = cn.rfind('(') {
        if cn.ends_with(')') {
            return cn[lp + 1..cn.len() - 1].to_string();
        }
    }
    String::new()
}

pub fn parse_p12(der: &[u8], password: &str) -> CertInfo {
    let pfx = match p12::PFX::parse(der) {
        Ok(p) => p,
        Err(e) => return CertInfo { ok: false, error: format!("PFX: {}", e), ..Default::default() },
    };
    if let Err(e) = pfx.verify_mac(password) {
        return CertInfo { ok: false, error: format!("MAC: {}", e), ..Default::default() };
    }
    let certs = match pfx.cert_bags(password) {
        Ok(c) => c,
        Err(e) => return CertInfo { ok: false, error: format!("certs: {}", e), ..Default::default() },
    };
    if certs.is_empty() {
        return CertInfo { ok: false, error: "empty p12".into(), ..Default::default() };
    }
    let der_cert = &certs[0];
    let (_, cert) = match X509Certificate::from_der(der_cert) {
        Ok(x) => x,
        Err(e) => return CertInfo { ok: false, error: format!("x509: {}", e), ..Default::default() },
    };
    let cn = cert
        .subject()
        .iter_common_name()
        .next()
        .and_then(|x| x.as_str().ok())
        .unwrap_or("")
        .to_string();
    let team_id = extract_team_id(&cn);
    let not_before = cert.validity().not_before.to_rfc2822().unwrap_or_default();
    let not_after = cert.validity().not_after.to_rfc2822().unwrap_or_default();
    let serial = cert.raw_serial_as_string();
    CertInfo {
        ok: true,
        error: String::new(),
        common_name: cn,
        team_id,
        not_before,
        not_after,
        serial,
        subject: cert.subject().to_string(),
        issuer: cert.issuer().to_string(),
    }
}
