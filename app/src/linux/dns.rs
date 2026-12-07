use crate::Core;
use serde_json::Value;
use std::{path::Path, process::Command};

const LEASE: &str = "/var/lib/focus-dns/lease";
const HELPER: &str = "/usr/lib/focus/dns-lease";

pub fn lease_exists() -> bool {
    Path::new(LEASE).exists()
}

fn run_command(executable: &str, arguments: &[&str]) -> Result<String, String> {
    let output = Command::new(executable)
        .args(arguments)
        .output()
        .map_err(|e| e.to_string())?;
    if output.status.success() {
        Ok(String::from_utf8_lossy(&output.stdout).into_owned())
    } else {
        let error = String::from_utf8_lossy(&output.stderr);
        Err(if error.trim().is_empty() {
            format!("{} returned {}", executable, output.status)
        } else {
            error.trim().to_string()
        })
    }
}

fn verified() -> Result<bool, String> {
    let response = run_command(
        "/usr/bin/curl",
        &[
            "-q",
            "--fail",
            "--silent",
            "--show-error",
            "--max-time",
            "8",
            "--noproxy",
            "*",
            "https://test.nextdns.io/",
        ],
    )?;
    let payload: Value = serde_json::from_str(&response).map_err(|error| error.to_string())?;
    Ok(payload["status"] == "ok"
        && payload["protocol"]
            .as_str()
            .is_some_and(|value| value.eq_ignore_ascii_case("doh"))
        && payload["profile"]
            .as_str()
            .is_some_and(|value| !value.is_empty()))
}

pub fn run(core: &Core, mode: &str, minutes: Option<u64>) -> Result<String, String> {
    if core.dry {
        return Ok("STATUS on".into());
    }
    match mode {
        "off" => {
            let profile = core.require_dns_profile()?;
            let minutes = minutes
                .filter(|minutes| (1..=60).contains(minutes))
                .ok_or("Invalid pause duration")?;
            run_command(
                "/usr/bin/pkexec",
                &[HELPER, "pause", &minutes.to_string(), profile],
            )
        }
        "on" => {
            let profile = core.require_dns_profile()?;
            if lease_exists() {
                return run_command("/usr/bin/pkexec", &[HELPER, "resume"]);
            }
            if verified().unwrap_or(false) {
                return Ok("STATUS on".into());
            }
            run_command("/usr/bin/pkexec", &[HELPER, "enable", profile])
        }
        "lease-ended" if lease_exists() => Err("NextDNS recovery is still pending.".into()),
        "lease-ended" => Ok("STATUS on".into()),
        "status" | "peek-status" | "test" => {
            if lease_exists() || core.dns_profile().is_none() {
                return Ok("STATUS off".into());
            }
            match verified() {
                Ok(true) => Ok("STATUS on".into()),
                Ok(false) => Ok("STATUS off".into()),
                Err(_) if mode != "peek-status" => Ok("STATUS offline".into()),
                Err(error) => Err(error),
            }
        }
        _ => Err("Unknown Linux DNS operation.".into()),
    }
}
