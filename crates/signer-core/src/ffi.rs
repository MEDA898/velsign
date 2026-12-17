use std::ffi::{c_char, c_void, CStr, CString};
use std::slice;
use std::sync::OnceLock;

static VERSION: OnceLock<CString> = OnceLock::new();
static ARCH: OnceLock<CString> = OnceLock::new();

fn to_c(s: String) -> *mut c_char {
    CString::new(s).unwrap_or_else(|_| CString::new("{}").unwrap()).into_raw()
}

#[no_mangle]
pub extern "C" fn rs_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe { drop(CString::from_raw(ptr)); }
    }
}

#[no_mangle]
pub extern "C" fn rs_core_version() -> *const c_char {
    VERSION.get_or_init(|| CString::new("0.2.0-alpha").unwrap()).as_ptr()
}

#[no_mangle]
pub extern "C" fn rs_core_arch() -> *const c_char {
    ARCH.get_or_init(|| CString::new("arm64").unwrap()).as_ptr()
}

#[no_mangle]
pub extern "C" fn rs_self_test() -> i32 {
    if std::mem::size_of::<usize>() == 8 { 1 } else { 0 }
}

#[no_mangle]
pub extern "C" fn rs_parse_p12(
    der_ptr: *const u8,
    der_len: usize,
    pass_ptr: *const u8,
    pass_len: usize,
) -> *mut c_char {
    let der: &[u8] = if der_ptr.is_null() || der_len == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(der_ptr, der_len) }
    };
    let pass = if pass_ptr.is_null() || pass_len == 0 {
        ""
    } else {
        unsafe { std::str::from_utf8(slice::from_raw_parts(pass_ptr, pass_len)).unwrap_or("") }
    };
    let info = crate::cert::parse_p12(der, pass);
    to_c(serde_json::to_string(&info).unwrap_or_else(|_| "{}".into()))
}

#[no_mangle]
pub extern "C" fn rs_parse_profile(data_ptr: *const u8, len: usize) -> *mut c_char {
    let data: &[u8] = if data_ptr.is_null() || len == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(data_ptr, len) }
    };
    let info = crate::profile::parse_profile(data);
    to_c(serde_json::to_string(&info).unwrap_or_else(|_| "{}".into()))
}

#[no_mangle]
pub extern "C" fn rs_inspect_ipa(path: *const c_char, icon_out: *const c_char) -> *mut c_char {
    let p = if path.is_null() { String::new() } else { unsafe { CStr::from_ptr(path).to_string_lossy().to_string() } };
    let ic = if icon_out.is_null() { String::new() } else { unsafe { CStr::from_ptr(icon_out).to_string_lossy().to_string() } };
    let info = crate::ipa::inspect_ipa(&p, &ic);
    to_c(serde_json::to_string(&info).unwrap_or_else(|_| "{}".into()))
}

#[no_mangle]
pub extern "C" fn rs_sign_ipa(
    ipa: *const c_char,
    p12: *const c_char,
    password: *const c_char,
    profile: *const c_char,
    output: *const c_char,
    workdir: *const c_char,
    cb: Option<extern "C" fn(i32, *const c_char, *mut c_void)>,
    ctx: *mut c_void,
) -> *mut c_char {
    let s = |p: *const c_char| -> String {
        if p.is_null() { String::new() } else { unsafe { CStr::from_ptr(p).to_string_lossy().to_string() } }
    };
    let result = crate::signing::sign_ipa(
        &s(ipa), &s(p12), &s(password), &s(profile),
        &s(output), &s(workdir), cb, ctx,
    );
    to_c(serde_json::to_string(&result).unwrap_or_else(|_| "{}".into()))
}
