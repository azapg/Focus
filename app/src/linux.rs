pub mod dns;

use std::{fs, path::PathBuf, sync::Arc};
use tauri::State;

pub fn profile(dry: bool) -> PathBuf {
    focus_browser_host::linux_data_home().join(if dry { "FocusDNS-dry" } else { "FocusDNS" })
}

pub fn is_tracking(dir: &std::path::Path) -> bool {
    dir.join("tracking-enabled").is_file()
}

#[tauri::command]
pub fn tracking_enabled(core: State<'_, Arc<crate::Core>>) -> bool {
    !core.dry && is_tracking(&core.dir)
}

#[tauri::command]
pub fn set_tracking(enabled: bool, core: State<'_, Arc<crate::Core>>) -> Result<bool, String> {
    if core.dry {
        return Err("Screen time is disabled in practice mode.".into());
    }
    let path = core.dir.join("tracking-enabled");
    if enabled {
        focus_browser_host::durable_atomic_write(&path, b"enabled\n").map_err(|e| e.to_string())?;
    } else if let Err(error) = fs::remove_file(path) {
        if error.kind() != std::io::ErrorKind::NotFound {
            return Err(error.to_string());
        }
    }
    Ok(enabled)
}
