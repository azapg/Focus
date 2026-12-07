# Focus for Omarchy

Focus opens from its icon in the Omarchy top bar. It keeps the desktop OLED dashboard and opens over the current workspace. Escape or clicking outside dismisses the panel while timers, protection, and enabled tracking continue in the background.

![Focus Today over a fictional draft editor](screenshots/today.png)

[Settings](screenshots/settings.png) · [Store](screenshots/store.png)

## Install

Build on Omarchy with `base-devel`, `cargo`, `npm`, `qt6-base`, `wayland-protocols`, `gtk-layer-shell`, and `webkit2gtk-4.1` installed.

```sh
omarchy/bin/package
sudo pacman -U build/omarchy/focus-omarchy-0.1.0-3-$(uname -m).pkg.tar.zst
focus-setup
```

`focus-setup` links the packaged widget into your Omarchy plugins and puts Focus in the right section of the bar. The widget starts Focus in the background when Omarchy loads it. Updates are installed through the Arch package.

## Use Focus

- Open **Today** or **Week** for activity, intentions, habits, and pause history. The coin menu opens the Store.
- Open **Settings → Laptop** to enable screen time, configure Ask, and set up Chrome or Chromium tracking and Peek. Screen time starts counting after you enable it and stops when idle or locked.
- Use **Settings → Protection** for the daily DNS-off limit, wait and duration controls, and Emergency Shield.
- Use **Settings → Devices** to connect a nearby phone or TV. The desktop keyring protects pairing credentials and needs to be available in your session.

Focus stores its Linux profile under `${XDG_DATA_HOME:-~/.local/share}/FocusDNS`. This package uses the same data formats as the Windows desktop app. Device credentials encrypted by Windows need to be paired again on Linux.

## NextDNS

Use a single [NextDNS CLI](https://github.com/nextdns/nextdns/wiki) profile in the standard host configuration with the service active and auto-activation enabled. Focus reads that profile from `/etc/nextdns.conf`. Ask uses the same gateway and NextDNS settings as the other desktop client.

Timed DNS-off pauses may ask for administrator authentication. Focus writes the restore deadline before changing protection. The system recovery unit restores NextDNS even if the dashboard closes, the process stops, or the machine restarts. If activation fails, recovery retries and records the failure in the system journal. Scope grants keep DNS on and use NextDNS profile rules as on Windows.

## Verify

`omarchy/bin/test` runs the shared desktop regression suite and the Linux recovery script with a simulated resolver. In a disposable Hyprland session, use `focus --dry-run` for simulated DNS and a separate Focus profile.

The native session helper uses standard Wayland idle events and the vendored [Hyprland lock notification protocol](https://github.com/hyprwm/hyprland-protocols/blob/825b71324c8b1b49ef138d2e059e60c87bbe758c/protocols/hyprland-lock-notify-v1.xml).
