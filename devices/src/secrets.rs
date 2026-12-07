// Windows credentials stay bound to this Windows account using DPAPI.
#[cfg(windows)]
fn crypt(input: &[u8], protect: bool) -> Result<Vec<u8>, String> {
    use windows_sys::Win32::{Foundation::LocalFree, Security::Cryptography::*};
    let source = CRYPT_INTEGER_BLOB {
        cbData: input.len() as u32,
        pbData: input.as_ptr() as *mut u8,
    };
    let mut output = CRYPT_INTEGER_BLOB {
        cbData: 0,
        pbData: std::ptr::null_mut(),
    };
    let ok = unsafe {
        if protect {
            CryptProtectData(
                &source,
                std::ptr::null(),
                std::ptr::null(),
                std::ptr::null(),
                std::ptr::null(),
                CRYPTPROTECT_UI_FORBIDDEN,
                &mut output,
            )
        } else {
            CryptUnprotectData(
                &source,
                std::ptr::null_mut(),
                std::ptr::null(),
                std::ptr::null(),
                std::ptr::null(),
                CRYPTPROTECT_UI_FORBIDDEN,
                &mut output,
            )
        }
    };
    if ok == 0 {
        return Err("Could not access the Windows device credential. Pair the TV again.".into());
    }
    let bytes =
        unsafe { std::slice::from_raw_parts(output.pbData, output.cbData as usize).to_vec() };
    unsafe { LocalFree(output.pbData as _) };
    Ok(bytes)
}
#[cfg(all(not(windows), feature = "portable-test-harness"))]
fn crypt(input: &[u8], _: bool) -> Result<Vec<u8>, String> {
    // Explicit opt-in for disposable Linux test directories only. Never a production credential store.
    Ok(input.to_vec())
}
#[cfg(all(target_os = "linux", not(feature = "portable-test-harness")))]
fn crypt(input: &[u8], protect: bool) -> Result<Vec<u8>, String> {
    use std::{io::Write, process::{Command, Stdio}};
    let unavailable = || "Could not access the desktop keyring. Unlock it and try again.".to_string();
    let mut command = Command::new("/usr/bin/timeout");
    command.args(["--kill-after=1s", "15s", "/usr/bin/secret-tool"]).stderr(Stdio::null());
    if protect {
        let mut id = [0; 16];
        getrandom::getrandom(&mut id).map_err(|_| unavailable())?;
        let label: String = id.iter().map(|b| format!("{b:02x}")).collect();
        let mut child = command.args(["store", "--label", "Focus device credential", "focus-device", &label])
            .stdin(Stdio::piped()).stdout(Stdio::null()).spawn().map_err(|_| unavailable())?;
        let sent = child.stdin.take().ok_or_else(unavailable)?.write_all(input);
        let status = child.wait().map_err(|_| unavailable())?;
        return if sent.is_ok() && status.success() { Ok(label.into_bytes()) } else { Err(unavailable()) };
    }
    let id = std::str::from_utf8(input).map_err(|_| unavailable())?;
    if id.len() != 32 || !id.bytes().all(|byte| byte.is_ascii_hexdigit()) {
        return Err("Invalid desktop keyring reference.".into());
    }
    let result = command.args(["lookup", "focus-device", id]).output().map_err(|_| unavailable())?;
    if !result.status.success() {
        return Err(unavailable());
    }
    Ok(result.stdout.strip_suffix(b"\n").unwrap_or(&result.stdout).to_vec())
}

#[cfg(all(not(windows), not(target_os = "linux"), not(feature = "portable-test-harness")))]
fn crypt(_: &[u8], _: bool) -> Result<Vec<u8>, String> {
    Err("Device credentials require the Windows credential store".into())
}
pub fn protect(value: &str) -> Result<String, String> {
    let bytes = crypt(value.as_bytes(), true)?;
    Ok(bytes.iter().map(|b| format!("{b:02x}")).collect())
}
pub fn unprotect(value: &str) -> Result<String, String> {
    if !value.len().is_multiple_of(2) || !value.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err("Invalid saved credential".into());
    }
    let bytes: Vec<u8> = (0..value.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&value[i..i + 2], 16).unwrap())
        .collect();
    let bytes = crypt(&bytes, false)?;
    String::from_utf8(bytes).map_err(|_| "Invalid saved credential".into())
}
