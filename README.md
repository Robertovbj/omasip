# Omasip

[![CI](https://github.com/higorhgon/omasip/actions/workflows/ci.yml/badge.svg)](https://github.com/higorhgon/omasip/actions/workflows/ci.yml)

![Omasip main window](docs/screenshot.png)

Keyboard-first SIP softphone built in C++ and Qt 6 / Qt Quick following the [Omarchy](https://omarchy.org) desktop conventions, powered by [PJSIP (`pjsua2`)](https://www.pjsip.org).

## Features

- **Audio & video SIP calls**: dialpad, DTMF (RFC 2833), mute, hold/resume, blind and attended transfers, multi-call switching, and video toggle.
- **Multiple SIP accounts**: UDP, TCP, and TLS transports, SRTP (`disabled` / `optional` / `mandatory`), outbound proxy, and automatic registration. Passwords are kept in the system keyring (`secret-tool`), never written to disk.
- **Local SQLite storage**: accent-insensitive search across contacts, call history, and SIP SIMPLE (`MESSAGE`) conversations.
- **Desktop integration**: live Omarchy theme (dark & light), Hyprland window rounding, live language switching (`en`, `pt-BR`, `da`, `ar` with RTL layout), D-Bus desktop notifications, and StatusNotifierItem tray integration without pulling in `QtWidgets`.
- **Cross-platform foundation**: clean `SipEngine` C++ abstraction backed by `PjsipEngine` (`libpjproject`) and `FakeSipEngine` for deterministic offscreen testing.

## Shortcuts

| Key | Action |
| --- | --- |
| `?` / `F1` | Show keyboard shortcuts |
| `F` | Click any control (Vimium hints, works inside dialogs too) |
| `0-9`, `*`, `#` | Dial digits or send DTMF |
| `Ctrl+K` | Focus search |
| `Alt+1` / `Alt+2` / `Alt+3` | Switch Recents, Contacts, Messages |
| `Ctrl+N` | New contact |
| `Ctrl+A` | Manage SIP accounts |
| `Ctrl+O` | Audio, video and codecs |
| `A` | Answer incoming call |
| `D` | Decline incoming call |
| `M` | Mute in call, or open message from dialpad |
| `P` | Pause or resume call |
| `V` | Toggle video in call, or start video call from dialpad |
| `K` | Show or hide in-call keypad |
| `T` | Transfer active call |
| `Esc` | Leave input or close dialog |
| `Ctrl+Q` | Quit Omasip |

## Building

### Arch Linux / Omarchy

```bash
# Install Qt6 and build tools
omarchy-pkg-add base-devel cmake qt6-base qt6-declarative qt6-svg qt6-wayland libsecret

# Build PJSIP 2.15.1 statically into build/pjsip (no sudo needed)
./bin/build-pjsip

./bin/build
./bin/test
cmake --install build --prefix ~/.local
```

### Ubuntu 24.04

```bash
sudo apt install build-essential cmake pkg-config libpjproject-dev \
  qt6-base-dev qt6-declarative-dev libqt6svg6-dev libsecret-tools
./bin/build
./bin/test
```

### macOS & Windows

CMake discovers `libpjproject` via `pkg-config` (`brew install pjproject` on macOS, or `vcpkg install pjsip` on Windows). When `libpjproject` is not present at build time, Omasip still builds and runs all tests cleanly and shows a banner in the window explaining how to link PJSIP for live calls.

## Releases

The [releases](https://github.com/higorhgon/omasip/releases) provide:

- `omasip-<version>-x86_64.AppImage`: portable Linux AppImage (Ubuntu 24.04+).
- `omasip-<version>-windows-x64-setup.exe` and `.zip`: Windows installer and portable package. Requires **Windows 10 version 1809 or later** (or Windows 11), the Qt 6 minimum — on older builds such as LTSB 2016 (1607) Omasip cannot launch and the installer refuses to install.
- `omasip-<version>-macos-x64.dmg`: macOS Intel image (macOS 13+).
- `omasip-<version>-android-arm64.apk`: Android ARM64 package.
