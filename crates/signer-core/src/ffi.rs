use std::ffi::CString;
use std::os::raw::c_char;
use std::sync::OnceLock;

static VERSION: OnceLock<CString> = OnceLock::new();
static ARCH: OnceLock<CString> = OnceLock::new();

#[no_mangle]
pub extern "C" fn rs_core_version() -> *const c_char {
    VERSION
        .get_or_init(|| CString::new("0.1.0-alpha").unwrap())
        .as_ptr()
}

#[no_mangle]
pub extern "C" fn rs_core_arch() -> *const c_char {
    ARCH
        .get_or_init(|| CString::new("arm64").unwrap())
        .as_ptr()
}

#[no_mangle]
pub extern "C" fn rs_self_test() -> i32 {
    let ok = std::mem::size_of::<usize>() == 8;
    if ok { 1 } else { 0 }
}
