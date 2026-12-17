use plist::Value as P;
use serde_json::{json, Value as J};
use std::{
    ffi::{c_char, CStr, CString},
    fs,
    io::Cursor,
    path::Path,
    sync::Mutex,
};
mod identity;
mod ipa;
type R<T> = Result<T, Box<dyn std::error::Error>>;
static PROGRESS: Mutex<(u32, Vec<String>)> = Mutex::new((0, vec![]));
fn step(n: u32, s: &str) {
    let mut p = PROGRESS.lock().unwrap_or_else(|e| e.into_inner());
    if n == 1 {
        p.1.clear()
    }
    p.0 = n;
    p.1.push(s.to_string())
}
fn get<'a>(j: &'a J, k: &str) -> R<&'a str> {
    j[k].as_str().ok_or_else(|| format!("Нет поля {k}").into())
}
fn field<'a>(p: &'a P, k: &str) -> R<&'a str> {
    p.as_dictionary()
        .and_then(|d| d.get(k))
        .and_then(P::as_string)
        .ok_or_else(|| format!("Нет поля {k}").into())
}
fn xml_string(p: &P) -> R<String> {
    let mut v = vec![];
    p.to_writer_xml(&mut v)?;
    Ok(String::from_utf8(v)?)
}

pub fn run(req: &J, password: &str) -> R<J> {
    match get(req, "op")? {
        "status" => {
            let p = PROGRESS.lock().unwrap_or_else(|e| e.into_inner());
            Ok(json!({"percent":p.0,"log":p.1}))
        }
        "test" => {
            let test = openssl::sha::sha256(b"abc")
                == [
                    0xba, 0x78, 0x16, 0xbf, 0x8f, 0x01, 0xcf, 0xea, 0x41, 0x41, 0x40, 0xde, 0x5d,
                    0xae, 0x22, 0x23, 0xb0, 0x03, 0x61, 0xa3, 0x96, 0x17, 0x7a, 0x9c, 0xb4, 0x10,
                    0xff, 0x61, 0xf2, 0x00, 0x15, 0xad,
                ];
            Ok(json!({"name":env!("CARGO_PKG_VERSION"),"arch":std::env::consts::ARCH,"ok":test}))
        }
        "cert" => Ok(identity::identity(get(req, "path")?, password)?.meta),
        "profile" => Ok(identity::profile(get(req, "path")?)?.meta),
        "project" => ipa::process(req, None),
        "sign" => ipa::process(req, Some(password)),
        _ => Err("Неизвестная команда".into()),
    }
}
/// # Safety
/// Both pointers must reference valid NUL-terminated UTF-8 for this call.
#[no_mangle]
pub unsafe extern "C" fn rs_call(request: *const c_char, secret: *const c_char) -> *mut c_char {
    let reply = std::panic::catch_unwind(|| -> R<J> {
        if request.is_null() || secret.is_null() {
            return Err("Пустой запрос".into());
        }
        run(
            &serde_json::from_slice(CStr::from_ptr(request).to_bytes())?,
            CStr::from_ptr(secret).to_str()?,
        )
    });
    let out = match reply {
        Ok(Ok(v)) => v,
        Ok(Err(e)) => json!({"error":e.to_string()}),
        Err(_) => json!({"error":"Ошибка обработки данных ядром"}),
    };
    CString::new(out.to_string()).unwrap().into_raw()
}
/// # Safety
/// Pass a pointer returned by rs_call exactly once.
#[no_mangle]
pub unsafe extern "C" fn rs_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr))
    }
}
