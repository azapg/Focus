use super::{classify, enrich, Sample, SleepCoverage, Tracker, BROWSERS};
use serde::Deserialize;
use std::{
    fs,
    io::{BufRead, BufReader},
    process::{Child, Command, Stdio},
    sync::{
        atomic::{AtomicBool, Ordering},
        mpsc,
    },
    thread,
    time::{Duration, Instant},
};

static PANEL_OPEN: AtomicBool = AtomicBool::new(false);

pub fn panel_open(open: bool) {
    PANEL_OPEN.store(open, Ordering::Relaxed);
}

#[derive(Deserialize)]
struct Window {
    available: bool,
    away: bool,
    #[serde(rename = "class")]
    class: String,
    pid: Option<u32>,
    title: String,
}

#[derive(Deserialize)]
#[serde(untagged)]
enum Frame {
    Window(Window),
    Sleep {
        sleeping: bool,
        wall_ms: u64,
        boot_ms: u64,
    },
}

pub struct Session {
    helper: Option<(Child, mpsc::Receiver<Frame>)>,
    retry_at: Instant,
    sleep: SleepCoverage,
}

impl Session {
    pub fn new() -> Self {
        Self {
            helper: None,
            retry_at: Instant::now(),
            sleep: SleepCoverage::default(),
        }
    }

    fn stop(&mut self) {
        self.sleep = SleepCoverage::default();
        if let Some((mut child, _)) = self.helper.take() {
            let _ = child.kill();
            let _ = child.wait();
        }
    }

    pub fn sample(&mut self, now: u64, tracker: &Tracker) -> (Sample, Option<u64>, bool) {
        let dir = &tracker.data_dir;
        let gap = (Sample::Away(None), None, false);
        if !dir.join("tracking-enabled").is_file() {
            self.stop();
            return gap;
        }
        if self.helper.is_none() && Instant::now() >= self.retry_at {
            self.retry_at = Instant::now() + Duration::from_secs(15);
            self.helper = start().ok();
        }
        let Some((_, receiver)) = &self.helper else {
            return gap;
        };
        let mut latest = None;
        loop {
            match receiver.try_recv() {
                Ok(Frame::Window(window)) => latest = Some(window),
                Ok(Frame::Sleep {
                    sleeping,
                    wall_ms,
                    boot_ms,
                }) => {
                    if tracker.coverage_enabled.load(Ordering::Relaxed) {
                        tracker.record_sleep(&mut self.sleep, sleeping, wall_ms, boot_ms);
                    } else {
                        self.sleep = SleepCoverage::default();
                    }
                }
                Err(mpsc::TryRecvError::Empty) => break,
                Err(mpsc::TryRecvError::Disconnected) => {
                    self.stop();
                    return gap;
                }
            }
        }
        let Some(window) = latest else {
            return gap;
        };
        if !window.available {
            return gap;
        }
        if window.away {
            return (Sample::Away(None), None, true);
        }
        if PANEL_OPEN.load(Ordering::Relaxed) {
            return (
                Sample::Active("FocusDNS".into(), "FocusDNS".into(), None),
                Some(0),
                true,
            );
        }
        if window.class.is_empty() {
            return gap;
        }
        let exe = window
            .pid
            .and_then(|pid| fs::read_link(format!("/proc/{pid}/exe")).ok())
            .and_then(|path| {
                path.file_name()
                    .map(|name| name.to_string_lossy().into_owned())
            });
        let chromium = exe
            .as_deref()
            .filter(|name| focus_browser_host::browser(name));
        let app_id = chromium.unwrap_or(&window.class);
        let (app, fallback) = classify(app_id, &window.title);
        let browser = window
            .pid
            .zip(chromium)
            .and_then(|(pid, name)| focus_browser_host::latest(dir, pid, name, now));
        let needs_route =
            chromium.is_some() || BROWSERS.contains(&app_id.to_ascii_lowercase().as_str());
        let active = enrich(app, fallback, browser);
        let verified = matches!(&active, Sample::Active(_, _, browser)
            if !needs_route || browser.as_ref().is_some_and(|context| context.url.is_some()));
        (active, Some(0), verified)
    }
}

fn start() -> std::io::Result<(Child, mpsc::Receiver<Frame>)> {
    let mut child = Command::new("/usr/lib/focus/focus-session")
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .spawn()?;
    let output = child.stdout.take().expect("session output pipe");
    let (tx, rx) = mpsc::sync_channel(8);
    thread::spawn(move || {
        for line in BufReader::new(output).lines().map_while(Result::ok) {
            if let Ok(window) = serde_json::from_str(&line) {
                if let Err(mpsc::TrySendError::Disconnected(_)) = tx.try_send(window) {
                    break;
                }
            }
        }
    });
    Ok((child, rx))
}
