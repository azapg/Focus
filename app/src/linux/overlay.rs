use gtk::{gdk, glib, prelude::*};
use gtk_layer_shell::{Edge, KeyboardMode, Layer, LayerShell};
use serde_json::{json, Value};
use std::{
    cell::RefCell,
    fs::OpenOptions,
    io::Write,
    path::{Path, PathBuf},
    process::{Command, Stdio},
    time::Duration,
};
use tauri::{AppHandle, Emitter, Manager, WebviewWindow, Wry};

struct Panel {
    layer: gtk::ApplicationWindow,
    content: gtk::Box,
    monitor: Option<gdk::Monitor>,
}

thread_local! {
    static PANEL: RefCell<Option<Panel>> = const { RefCell::new(None) };
}

pub struct Request {
    monitor: Option<String>,
    edge: Edge,
}

impl Request {
    pub fn from_args(args: &[String]) -> Option<Self> {
        if !args
            .iter()
            .any(|arg| ["--toggle", "--panel", "--dry-run"].contains(&arg.as_str()))
        {
            return None;
        }
        let value = |key| {
            args.windows(2)
                .find(|pair| pair[0] == key)
                .map(|pair| pair[1].as_str())
        };
        let edge = match value("--edge") {
            Some("bottom") => Edge::Bottom,
            Some("left") => Edge::Left,
            Some("right") => Edge::Right,
            _ => Edge::Top,
        };
        Some(Self {
            monitor: value("--monitor").map(str::to_owned),
            edge,
        })
    }
}

pub fn builder(dry: bool) -> tauri::Builder<Wry> {
    let builder = tauri::Builder::default();
    if dry {
        return builder;
    }
    builder.plugin(tauri_plugin_single_instance::init(|app, args, _| {
        if let Some(request) = Request::from_args(&args) {
            let handle = app.clone();
            let _ = app.run_on_main_thread(move || toggle(&handle, &request));
        }
    }))
}

pub fn webview(app: &tauri::App<Wry>) -> tauri::Result<WebviewWindow> {
    tauri::WebviewWindowBuilder::from_config(app, &app.config().app.windows[0])?
        .initialization_script("window.__FOCUS_OMARCHY__ = true;")
        .on_navigation(|url| url.scheme() == "tauri" && url.host_str() == Some("localhost"))
        .build()
}

pub fn setup(
    win: &WebviewWindow,
    request: Option<&Request>,
) -> Result<(), Box<dyn std::error::Error>> {
    if !gtk_layer_shell::is_supported() {
        return Err("Focus needs a Wayland compositor with layer-shell support".into());
    }
    let host = win.gtk_window()?;
    let app = host.application().ok_or("GTK application unavailable")?;
    let content = win.default_vbox()?;
    // Tao has already realized its window. Reparent the live WebKit view
    // into a GtkWindow that is created as a layer surface from the start.
    host.remove(&content);
    let layer = gtk::ApplicationWindow::new(&app);
    layer.set_title("Focus");
    layer.set_decorated(false);
    layer.set_app_paintable(true);
    if let Some(visual) = WidgetExt::screen(&layer).and_then(|screen| screen.rgba_visual()) {
        layer.set_visual(Some(&visual));
    }

    layer.init_layer_shell();
    layer.set_layer(Layer::Overlay);
    layer.set_namespace("focus-panel");
    layer.set_exclusive_zone(0);
    for edge in [Edge::Top, Edge::Right, Edge::Bottom, Edge::Left] {
        layer.set_anchor(edge, true);
    }

    let layout = gtk::Overlay::new();
    let backdrop = gtk::EventBox::new();
    backdrop.set_visible_window(false);
    let handle = win.app_handle().clone();
    backdrop.connect_button_press_event(move |_, _| {
        dismiss(&handle);
        glib::Propagation::Stop
    });
    layout.add(&backdrop);
    layout.add_overlay(&content);
    layer.add(&layout);
    let handle = win.app_handle().clone();
    layer.connect_delete_event(move |_, _| {
        dismiss(&handle);
        glib::Propagation::Stop
    });
    PANEL.with_borrow_mut(|panel| {
        *panel = Some(Panel {
            layer,
            content,
            monitor: None,
        })
    });
    if let Some(request) = request {
        toggle(win.app_handle(), request);
    }
    Ok(())
}

fn requested_monitor(request: &Request) -> Option<gdk::Monitor> {
    let display = gdk::Display::default()?;
    let list = Command::new("/usr/bin/hyprctl")
        .args(["-j", "monitors"])
        .output()
        .ok()
        .and_then(|output| serde_json::from_slice::<Value>(&output.stdout).ok());
    let monitor = list
        .as_ref()
        .and_then(Value::as_array)
        .and_then(|monitors| {
            request
                .monitor
                .as_ref()
                .and_then(|name| monitors.iter().find(|value| value["name"] == name.as_str()))
                .or_else(|| monitors.iter().find(|value| value["focused"] == true))
        });
    if let Some(monitor) = monitor {
        if let (Some(x), Some(y)) = (monitor["x"].as_i64(), monitor["y"].as_i64()) {
            if let Some(found) = display.monitor_at_point(x as i32 + 1, y as i32 + 1) {
                return Some(found);
            }
        }
    }
    display.primary_monitor().or_else(|| display.monitor(0))
}

fn toggle(app: &AppHandle, request: &Request) {
    let Some(monitor) = requested_monitor(request) else {
        return;
    };
    let visible = PANEL.with_borrow_mut(|panel| {
        let panel = panel.as_mut()?;
        let was_open = panel.layer.is_visible();
        if was_open {
            panel.layer.hide();
            if panel.monitor.as_ref() == Some(&monitor) {
                return Some(false);
            }
        }

        panel.layer.set_monitor(&monitor);
        let work = monitor.workarea();
        panel.content.set_size_request(
            work.width().min(780),
            work.height().saturating_sub(48).clamp(1, 760),
        );
        panel.content.set_halign(if request.edge == Edge::Left {
            gtk::Align::Start
        } else {
            gtk::Align::End
        });
        panel.content.set_valign(if request.edge == Edge::Bottom {
            gtk::Align::End
        } else {
            gtk::Align::Start
        });
        panel.monitor = Some(monitor);
        panel.layer.set_keyboard_mode(KeyboardMode::Exclusive);
        panel.layer.show_all();
        let layer = panel.layer.downgrade();
        glib::timeout_add_local_once(Duration::from_millis(150), move || {
            if let Some(layer) = layer.upgrade() {
                layer.set_keyboard_mode(KeyboardMode::OnDemand);
            }
        });
        Some(true)
    });
    if let Some(visible) = visible {
        focus_dns::activity::panel_open(visible);
        let _ = app.emit("omarchy-panel", visible);
    }
}

pub fn dismiss(app: &AppHandle) {
    let handle = app.clone();
    let _ = app.run_on_main_thread(move || {
        let hidden = PANEL.with_borrow(|panel| {
            panel.as_ref().is_some_and(|panel| {
                if !panel.layer.is_visible() {
                    return false;
                }
                panel.layer.hide();
                true
            })
        });
        if hidden {
            focus_dns::activity::panel_open(false);
            let _ = handle.emit("omarchy-panel", false);
        }
    });
}

pub fn open_from_peek(app: &AppHandle) {
    let handle = app.clone();
    let _ = app.run_on_main_thread(move || {
        let open =
            PANEL.with_borrow(|panel| panel.as_ref().is_some_and(|panel| panel.layer.is_visible()));
        if !open {
            toggle(
                &handle,
                &Request {
                    monitor: None,
                    edge: Edge::Top,
                },
            );
        }
        let _ = handle.emit("peek-open-pause", ());
    });
}

pub fn lock(dir: &Path) {
    if let Err(error) = Command::new("/usr/share/omarchy/bin/omarchy-system-lock")
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    {
        append_log(dir, &format!("Could not lock Omarchy: {error}"));
    }
}

#[tauri::command]
pub fn updater_status() -> Value {
    json!({ "status": "managed_by_package", "current_build_id": env!("FOCUS_BUILD_ID") })
}

pub fn append_log(dir: &Path, message: &str) {
    let line = format!(
        "{} {}\n",
        chrono::Local::now().format("%Y-%m-%d %H:%M:%S"),
        message
    );
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open(dir.join("focusdns.log"))
    {
        let _ = file.write_all(line.as_bytes());
    }
}

pub fn install_panic_hook(dir: PathBuf) {
    let previous = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |info| {
        append_log(&dir, &format!("Panic: {info}"));
        previous(info);
    }));
}
