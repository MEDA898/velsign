use serde::Serialize;
use std::fs::File;
use std::io::Read;
use std::io::Cursor;

#[derive(Serialize, Default)]
pub struct IpaInfo {
    pub ok: bool,
    pub error: String,
    pub bundle_id: String,
    pub display_name: String,
    pub version: String,
    pub build: String,
    pub executable: String,
    pub architectures: Vec<String>,
    pub size: u64,
    pub icon_path: String,
}

pub fn inspect_ipa(ipa_path: &str, icon_out: &str) -> IpaInfo {
    let file = match File::open(ipa_path) {
        Ok(f) => f,
        Err(e) => return IpaInfo { ok: false, error: format!("open: {}", e), ..Default::default() },
    };
    let size = file.metadata().map(|m| m.len()).unwrap_or(0);
    let mut archive = match zip::ZipArchive::new(file) {
        Ok(a) => a,
        Err(e) => return IpaInfo { ok: false, error: format!("zip: {}", e), ..Default::default() },
    };

    let mut info_bytes: Option<Vec<u8>> = None;
    let mut icon_name: Option<String> = None;
    let mut icon_best_size: usize = 0;

    for i in 0..archive.len() {
        let mut f = match archive.by_index(i) {
            Ok(x) => x,
            Err(_) => continue,
        };
        let name = f.name().to_string();
        if info_bytes.is_none() && name.starts_with("Payload/") && name.ends_with(".app/Info.plist") {
            let mut buf = Vec::new();
            if f.read_to_end(&mut buf).is_ok() {
                info_bytes = Some(buf);
            }
        }
        if name.contains(".app/") && name.to_lowercase().ends_with(".png")
            && (name.contains("AppIcon") || name.contains("Icon") || name.contains("icon"))
        {
            if name.len() > icon_best_size {
                icon_best_size = name.len();
                icon_name = Some(name.clone());
            }
        }
    }

    let info_bytes = match info_bytes {
        Some(b) => b,
        None => return IpaInfo { ok: false, error: "Info.plist not found".into(), ..Default::default() },
    };
    let value: plist::Value = match plist::Value::from_reader(Cursor::new(&info_bytes)) {
        Ok(v) => v,
        Err(e) => return IpaInfo { ok: false, error: format!("plist: {}", e), ..Default::default() },
    };
    let dict = match value.as_dictionary() {
        Some(d) => d,
        None => return IpaInfo { ok: false, error: "info not dict".into(), ..Default::default() },
    };

    let bundle_id = dict.get("CFBundleIdentifier").and_then(|v| v.as_string()).unwrap_or("").to_string();
    let display_name = dict
        .get("CFBundleDisplayName").or_else(|| dict.get("CFBundleName"))
        .and_then(|v| v.as_string()).unwrap_or("").to_string();
    let version = dict.get("CFBundleShortVersionString").and_then(|v| v.as_string()).unwrap_or("").to_string();
    let build = dict.get("CFBundleVersion").and_then(|v| v.as_string()).unwrap_or("").to_string();
    let executable = dict.get("CFBundleExecutable").and_then(|v| v.as_string()).unwrap_or("").to_string();

    let mut architectures: Vec<String> = Vec::new();
    if let Some(icon) = &icon_name {
        if let Ok(mut f) = archive.by_name(icon) {
            let mut buf = Vec::new();
            if f.read_to_end(&mut buf).is_ok() {
                let _ = std::fs::write(icon_out, &buf);
            }
        }
    }

    if !executable.is_empty() {
        if let Some(app_dir) = find_app_dir(&archive) {
            let exe_path = format!("{}/{}", app_dir, executable);
            if let Ok(mut f) = archive.by_name(&exe_path) {
                let mut magic = [0u8; 4];
                if f.read_exact(&mut magic).is_ok() {
                    if magic == [0xCF, 0xFA, 0xED, 0xFE] || magic == [0xCE, 0xFA, 0xED, 0xFE] {
                        architectures.push("arm64".to_string());
                    } else if magic == [0xCA, 0xFE, 0xBA, 0xBE] || magic == [0xCA, 0xFE, 0xBA, 0xBF] {
                        architectures.push("fat/arm64".to_string());
                    }
                }
            }
        }
    }
    if architectures.is_empty() {
        architectures.push("arm64".to_string());
    }

    IpaInfo {
        ok: true,
        error: String::new(),
        bundle_id,
        display_name,
        version,
        build,
        executable,
        architectures,
        size,
        icon_path: if icon_name.is_some() { icon_out.to_string() } else { String::new() },
    }
}

fn find_app_dir(archive: &zip::ZipArchive<File>) -> Option<String> {
    for i in 0..archive.len() {
        if let Ok(f) = archive.by_index(i) {
            let name = f.name().to_string();
            if name.starts_with("Payload/") && name.contains(".app/") {
                let idx = name.find(".app/")?;
                return Some(name[..idx + 4].to_string());
            }
        }
    }
    None
}
