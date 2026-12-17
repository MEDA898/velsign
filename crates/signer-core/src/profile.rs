use serde::Serialize;
use std::io::Cursor;

#[derive(Serialize, Default)]
pub struct ProfileInfo {
    pub ok: bool,
    pub error: String,
    pub name: String,
    pub team_id: String,
    pub app_id: String,
    pub expiration: String,
    pub uuid: String,
    pub device_count: usize,
    pub devices: Vec<String>,
    pub entitlements_xml: String,
}

fn find_sub(hay: &[u8], needle: &[u8]) -> Option<usize> {
    hay.windows(needle.len()).position(|w| w == needle)
}

pub fn parse_profile(der: &[u8]) -> ProfileInfo {
    let start = match find_sub(der, b"<?xml").or_else(|| find_sub(der, b"<plist")) {
        Some(s) => s,
        None => return ProfileInfo { ok: false, error: "plist not found".into(), ..Default::default() },
    };
    let end_marker = b"</plist>";
    let end = match find_sub(&der[start..], end_marker) {
        Some(e) => start + e + end_marker.len(),
        None => return ProfileInfo { ok: false, error: "end not found".into(), ..Default::default() },
    };
    let xml_bytes = &der[start..end];
    let value: plist::Value = match plist::Value::from_reader(Cursor::new(xml_bytes)) {
        Ok(v) => v,
        Err(e) => return ProfileInfo { ok: false, error: format!("plist: {}", e), ..Default::default() },
    };
    let dict = match value.as_dictionary() {
        Some(d) => d,
        None => return ProfileInfo { ok: false, error: "not dict".into(), ..Default::default() },
    };
    let name = dict.get("Name").and_then(|v| v.as_string()).unwrap_or("").to_string();
    let uuid = dict.get("UUID").and_then(|v| v.as_string()).unwrap_or("").to_string();
    let team_id = dict
        .get("TeamIdentifier")
        .and_then(|v| v.as_array())
        .and_then(|a| a.first())
        .and_then(|v| v.as_string())
        .unwrap_or("")
        .to_string();
    let devices: Vec<String> = dict
        .get("ProvisionedDevices")
        .and_then(|v| v.as_array())
        .map(|a| a.iter().filter_map(|v| v.as_string().map(|s| s.to_string())).collect())
        .unwrap_or_default();
    let expiration = dict
        .get("ExpirationDate")
        .and_then(|v| v.as_date())
        .map(|d| format!("{:?}", d))
        .unwrap_or_default();
    let mut app_id = String::new();
    let mut entitlements_xml = String::new();
    if let Some(ent) = dict.get("Entitlements").and_then(|v| v.as_dictionary()) {
        if let Some(aid) = ent.get("application-identifier").and_then(|v| v.as_string()) {
            app_id = aid.to_string();
        }
        let mut buf = Vec::new();
        let mut val = plist::Value::Dictionary(ent.clone());
        if val.to_writer_xml(&mut buf).is_ok() {
            entitlements_xml = String::from_utf8_lossy(&buf).to_string();
        }
    }
    ProfileInfo {
        ok: true,
        error: String::new(),
        name,
        team_id,
        app_id,
        expiration,
        uuid,
        device_count: devices.len(),
        devices,
        entitlements_xml,
    }
}
