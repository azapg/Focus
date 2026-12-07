# Focus for Omarchy

![Focus tiled beside a fictional draft editor](screenshots/tiled.png)

Open **Focus** from the Omarchy app launcher. Hyprland gives it a regular tile on the current workspace. Focus keeps its pure-black OLED canvas, dock, and Today and Week dashboard even if the desktop uses a light theme.

In a narrow split, the Screen time and Pauses cards stack below Intentions. At 700 logical pixels, [the two cards sit side by side](screenshots/wide.png). Select **DNS** in the dock to jump straight to Pauses.

Closing the window frees the tile. Focus keeps an active intention and any enabled tracking running in the background. Open Focus again to bring the window back. Use **Quit Focus** in the menu to stop the background process.

## Build and install

From the repository root on Omarchy, with `base-devel`, `qt6-base`, `qt6-declarative`, `qt6-svg`, `qt6-wayland` and `wayland-protocols` installed:

```sh
omarchy/bin/package
sudo pacman -U build/omarchy/focus-omarchy-0.1.0-2-$(uname -m).pkg.tar.zst
```

For a local build, run `omarchy/bin/build`. Run `build/omarchy/focus --demo` to try intentions, activity and DNS pauses with fictional data. Demo mode keeps its data in memory and skips system services.

## Use Focus

- In **Today**, set what you're working on, what done looks like and how much time you want. Focus saves it locally and asks how it went when time is up.
- Choose **Track screen time** to start counting the foreground app. Focus stores app IDs and time totals on this computer. Tracking stops when the session is locked, after two minutes without input, or when you choose **Stop tracking** from the menu. Use Hyprland with `ext-idle-notify` v2 and `hyprland-lock-notify` v1 support.
- To use tracking from the start of your session, you can launch `focus --background` from your own desktop startup. The package starts no per-user processes on its own.

| Shortcut | Action |
| --- | --- |
| Ctrl+1 / Ctrl+2 | Today / Week |
| Ctrl+N | Set an intention |
| Ctrl+W | Close the window |
| Ctrl+Q | Quit Focus |
| ? | Show shortcuts |

## NextDNS

Set up the [NextDNS CLI](https://github.com/nextdns/nextdns/wiki) as an activated, boot-enabled systemd host service with one standard profile. Open Focus and look for **NextDNS verified**. Focus checks the local service and makes a small request to NextDNS’s status endpoint. Browsers using their own resolver can behave differently.

Choose 1, 5, 10 or 30 minutes, give a reason, and authenticate as an administrator. Focus records the requested duration and reason locally. During a pause, **Turn DNS on** can end it early. The system recovery service runs independently of the window. It restores NextDNS on expiry and recovers an interrupted pause after reboot. Until activation succeeds, it retries and logs to the system journal under `focus-dns-recovery.service`.

The Omarchy port currently covers local intentions, app-level screen time and timed host DNS pauses. Ask, daily DNS limits, habits, Store, browser activity and phone/TV pairing are still on the existing clients. Omarchy does not import Windows history.

## Checks

`omarchy/bin/test` drives the actual QML offscreen and tests the DNS lease with a simulated resolver. The tests use temporary data and make no changes to system DNS. For sample screenshots, run `FOCUS_CAPTURE_DIR="$PWD/build/omarchy-evidence" omarchy/bin/test`.

The lock notification protocol is vendored from the [Hyprland protocol repository](https://github.com/hyprwm/hyprland-protocols/blob/825b71324c8b1b49ef138d2e059e60c87bbe758c/protocols/hyprland-lock-notify-v1.xml) with its license.
