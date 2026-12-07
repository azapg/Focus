use crate::{now_ms, Core};
use focus_browser_host::{peek_history, read_frame_bounded, write_frame};
use serde_json::{json, Value};
use std::{
    process::{Command, Stdio},
    sync::{Arc, Mutex},
};
use tauri::State;

static FETCH: Mutex<()> = Mutex::new(());

#[tauri::command]
pub async fn peek_link(url: String, core: State<'_, Arc<Core>>) -> Result<Value, String> {
    if core.dry {
        return Ok(json!({ "refusal": "protection_off" }));
    }
    let core = core.inner().clone();
    Ok(tauri::async_runtime::spawn_blocking(move || {
        let Ok(_active) = FETCH.try_lock() else {
            return json!({ "refusal": "unavailable" });
        };
        fetch(url.trim(), &core).unwrap_or_else(|| json!({ "refusal": "unavailable" }))
    })
    .await
    .map_err(|_| "Peek worker failed")?)
}

fn fetch(url: &str, core: &Core) -> Option<Value> {
    if url.len() > 8192 {
        return Some(json!({ "refusal": "unsupported" }));
    }
    if !core.peek_protected() {
        return Some(json!({ "refusal": "protection_off" }));
    }
    let profile = core.dns_profile()?;
    let mut worker = Command::new("/usr/bin/timeout")
        .args([
            "--kill-after=1s",
            "30s",
            "/usr/lib/focus/focus-browser-host",
            "--peek-worker",
        ])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let result = (|| {
        let input = worker.stdin.as_mut()?;
        let output = worker.stdout.as_mut()?;
        write_frame(input, &json!({ "url": url, "profile": profile })).ok()?;
        for _ in 0..4 {
            let reply: Value =
                serde_json::from_slice(&read_frame_bounded(output, 1024 * 1024).ok()??).ok()?;
            if reply.get("check_protection") == Some(&Value::Bool(true)) {
                write_frame(input, &core.peek_protected()).ok()?;
            } else {
                return Some(reply);
            }
        }
        None
    })();
    let _ = worker.kill();
    let _ = worker.wait();
    if result
        .as_ref()
        .is_some_and(|reply| reply.get("snapshot").is_some())
    {
        let _ = peek_history::record(&core.dir, now_ms());
    }
    result
}
