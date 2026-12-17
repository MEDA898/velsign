use crate::profile as profile_mod;
use apple_codesign::{SigningKey, SigningSettings, UnifiedSigner};
use serde::Serialize;
use std::ffi::{c_char, c_void, CString};
use std::fs;
use std::io::{Read, Write};
use std::path::Path;
use zip::write::SimpleFileOptions;
use zip::{ZipArchive, ZipWriter};

pub type ProgressCb = extern "C" fn(i32, *const c_char, *mut c_void);

#[derive(Serialize, Default)]
pub struct SignResult {
    pub ok: bool,
    pub error: String,
    pub output_path: String,
    pub log: Vec<String>,
}

fn emit(cb: Option<ProgressCb>, ctx: *mut c_void, pct: i32, msg: &str, log: &mut Vec<String>) {
    log.push(msg.to_string());
    if let Some(f) = cb {
        if let Ok(cs) = CString::new(msg) {
            f(pct, cs.as_ptr(), ctx);
        }
    }
}

pub fn sign_ipa(
    ipa_path: &str,
    p12_path: &str,
    password: &str,
    profile_path: &str,
    output_path: &str,
    workdir: &str,
    cb: Option<ProgressCb>,
    ctx: *mut c_void,
) -> SignResult {
    let mut log = Vec::new();
    let mut res = SignResult::default();
    match sign_inner(ipa_path, p12_path, password, profile_path, output_path, workdir, cb, ctx, &mut log) {
        Ok(()) => {
            res.ok = true;
            res.output_path = output_path.to_string();
        }
        Err(e) => {
            res.ok = false;
            res.error = e;
        }
    }
    res.log = log;
    res
}

fn sign_inner(
    ipa_path: &str,
    p12_path: &str,
    password: &str,
    profile_path: &str,
    output_path: &str,
    workdir: &str,
    cb: Option<ProgressCb>,
    ctx: *mut c_void,
    log: &mut Vec<String>,
) -> Result<(), String> {
    emit(cb, ctx, 2, "Загрузка входных файлов", log);
    let ipa_data = fs::read(ipa_path).map_err(|e| format!("ipa: {}", e))?;
    let p12_data = fs::read(p12_path).map_err(|e| format!("p12: {}", e))?;
    let profile_data = fs::read(profile_path).map_err(|e| format!("profile: {}", e))?;

    let pinfo = profile_mod::parse_profile(&profile_data);
    if !pinfo.ok {
        return Err(format!("profile: {}", pinfo.error));
    }
    let team_id = pinfo.team_id.clone();
    let bundle_id = pinfo.app_id.split('.').skip(1).collect::<Vec<_>>().join(".");
    emit(cb, ctx, 6, &format!("Профиль: {} • Team {}", pinfo.name, team_id), log);

    let ts = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let temp = std::path::PathBuf::from(workdir).join(format!("sign_{}", ts));
    fs::create_dir_all(&temp).map_err(|e| format!("mkdir: {}", e))?;

    emit(cb, ctx, 10, "Распаковка IPA", log);
    let mut archive = ZipArchive::new(std::io::Cursor::new(ipa_data)).map_err(|e| format!("zip: {}", e))?;
    archive.extract(&temp).map_err(|e| format!("extract: {}", e))?;

    let payload = temp.join("Payload");
    let mut app_path: Option<std::path::PathBuf> = None;
    if let Ok(rd) = fs::read_dir(&payload) {
        for e in rd.flatten() {
            let p = e.path();
            if p.extension().and_then(|s| s.to_str()) == Some("app") {
                app_path = Some(p);
                break;
            }
        }
    }
    let app_path = app_path.ok_or("no .app in Payload")?;
    emit(cb, ctx, 15, &format!("Найдено приложение: {:?}", app_path.file_name().unwrap_or_default()), log);

    fs::write(app_path.join("embedded.mobileprovision"), &profile_data)
        .map_err(|e| format!("embed profile: {}", e))?;

    emit(cb, ctx, 20, "Инициализация ключа подписи", log);
    let key = SigningKey::from_pkcs12_der(&p12_data, password)
        .map_err(|e| format!("signing key: {}", e))?;

    let mut settings = SigningSettings::default();
    settings.signing_key = Some(key);
    settings.team_id = Some(team_id);
    if !bundle_id.is_empty() {
        settings.identifier = Some(bundle_id);
    }

    emit(cb, ctx, 30, "Подпись Mach-O и CodeResources", log);
    let signer = UnifiedSigner::new(settings);
    signer.sign_path(&app_path).map_err(|e| format!("sign: {}", e))?;

    emit(cb, ctx, 88, "Упаковка IPA", log);
    let out_file = fs::File::create(output_path).map_err(|e| format!("create out: {}", e))?;
    let mut zw = ZipWriter::new(out_file);
    let opts = SimpleFileOptions::default().compression_method(zip::CompressionMethod::Deflated);
    add_dir(&mut zw, &payload, "Payload", opts)?;
    zw.finish().map_err(|e| format!("zip finish: {}", e))?;

    let _ = fs::remove_dir_all(&temp);
    emit(cb, ctx, 100, "Готово", log);
    Ok(())
}

fn add_dir(
    zw: &mut ZipWriter<fs::File>,
    dir: &Path,
    base: &str,
    opts: SimpleFileOptions,
) -> Result<(), String> {
    if !dir.is_dir() {
        return Ok(());
    }
    let rd = fs::read_dir(dir).map_err(|e| format!("read_dir: {}", e))?;
    for entry in rd.flatten() {
        let path = entry.path();
        let name = entry.file_name().to_string_lossy().to_string();
        let zip_path = format!("{}/{}", base, name);
        if path.is_dir() {
            add_dir(zw, &path, &zip_path, opts)?;
        } else {
            let mut f = fs::File::open(&path).map_err(|e| format!("open: {}", e))?;
            let mut buf = Vec::new();
            f.read_to_end(&mut buf).map_err(|e| format!("read: {}", e))?;
            zw.start_file(zip_path, opts).map_err(|e| format!("zip start: {}", e))?;
            zw.write_all(&buf).map_err(|e| format!("zip write: {}", e))?;
        }
    }
    Ok(())
}
