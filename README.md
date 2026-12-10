<div align="center">

<img src="gtk/data/icons/org.facelock.Facelock.svg" width="128" alt="NovID icon">

# NovID

**Infrared face authentication for Linux.**<br>
Unlock `sudo`, the GDM login and lock screen, and polkit prompts with your face,
and optionally your GNOME keyring too.

![License](https://img.shields.io/badge/license-GPL--3.0--or--later-3584e4)
![Arch Linux](https://img.shields.io/badge/Arch_Linux-supported-1793d1?logo=archlinux&logoColor=white)
![Debian](https://img.shields.io/badge/Debian_13-supported-a81d33?logo=debian&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu_25.04-supported-e95420?logo=ubuntu&logoColor=white)
![Fedora](https://img.shields.io/badge/Fedora_43-supported-51a2da?logo=fedora&logoColor=white)
![GNOME](https://img.shields.io/badge/GTK4_·_libadwaita-app-4a86cf?logo=gnome&logoColor=white)

[Install](#install) · [How it works](#how-it-works) · [Usage](#usage) · [Configuration](#configuration) · [Security](#security-notes)

</div>

---

## Features

| | |
| --- | --- |
| 🔦 **IR liveness** | Works with Windows Hello–style infrared cameras. The IR emitter must strobe and light your face, so photos and screens are refused. |
| 📷 **Webcam fallback** *(opt-in)* | Without an IR camera, a regular webcam can be used, with the MiniFASNet photo/screen check. |
| 🔑 **Never locks you out** | When the face path is unavailable (no camera, lid closed, SSH session, daemon down), PAM falls back to your password. |
| 🔐 **Keyring unlock** *(opt-in)* | Your login password is sealed with the TPM (`systemd-creds`) and handed to `pam_gnome_keyring` only after a face match at GDM login. |
| 🖥️ **GTK app** | Guided enrollment, a live recognition test, and one switch per place the face is used. |
| 👓 **Several profiles** | Enroll yourself with and without glasses; any profile can unlock. |
| 🧩 **Clean PAM edits** | Only marked lines are added to `/etc/pam.d`, and they are removed before uninstalling. |

## How it works

```mermaid
flowchart LR
    A["PAM<br/>sudo · GDM · polkit"] -->|D-Bus| B["facelockd"]
    B --> C["IR camera<br/>lit + dark frames"]
    C --> D{"Emitter<br/>strobes?"}
    D -->|no| X["Password"]
    D -->|yes| E["YuNet<br/>face detection"]
    E --> F["SFace<br/>embedding"]
    F --> G{"Matches an<br/>enrolled face?"}
    G -->|yes| OK["Unlocked"]
    G -->|no| X
```

The daemon runs as a sandboxed systemd service, starts on demand through
D-Bus, and can only reach the camera, the TPM, its own state and the files it
manages (`/etc/pam.d`, `/etc/facelock`).
Changing a setting goes through polkit and asks for an admin password.

## Install

> **Requirements:** an infrared camera, systemd, and Arch Linux, Debian 13,
> Ubuntu 25.04 or Fedora 43 (or newer, or a derivative). A TPM2 is needed only for the keyring option.

### Debian / Ubuntu

Download `facelock_*.deb` and `facelock-gtk_*.deb` from the
[latest release](https://github.com/Radinux/novid/releases/latest), then:

```sh
sudo apt install ./facelock_*.deb ./facelock-gtk_*.deb
```

The packages bundle ONNX Runtime (in `/usr/lib/facelock`) and the models.

### Fedora

Download `novid-*.rpm` and `novid-gtk-*.rpm` from the
[latest release](https://github.com/Radinux/novid/releases/latest), then:

```sh
sudo dnf install ./novid-*.rpm
```

Like the `.deb`, they bundle ONNX Runtime and the models. Fedora ships some
PAM files (such as `polkit-1`) only in `/usr/lib/pam.d`: turning face unlock on
there writes an override in `/etc/pam.d`, and turning it off removes it.

> [!NOTE]
> The Fedora packages are new and tested in containers only (install, models,
> uninstall). Face unlock at GDM and polkit with SELinux enforcing has not been
> checked on real hardware yet: reports are welcome.

### Arch Linux, or from source

```sh
git clone https://github.com/Radinux/novid.git
cd novid
./install.sh
```

Run it as your normal user; it asks for sudo when needed.

- **Arch** and derivatives: builds the `novid` and `novid-gtk` packages with
  `makepkg` and installs them with `pacman`.
- **Debian / Ubuntu**: installs the build dependencies, plus Rust through
  rustup if the packaged version is too old, then builds the `.deb` packages
  (`dist/debian/build-deb.sh`) and installs them with `apt`.

It ends by checking the result, one line per check: the daemon runs and
answers on D-Bus, the PAM module and the four models are in place, which
camera was found, and where face unlock is on.

```text
==> Checking the installation
    ✓ daemon installed (facelockd 0.1.6)
    ✓ PAM module is NovID's (/usr/lib/security/pam_facelock.so)
    ✓ models installed (4)
    ✓ daemon answers on D-Bus (version 0.1.6)
    ✓ infrared camera found: Integrated Camera
    ✓ face unlock on for: sudo polkit-1 gdm-password
==> All checks passed.
```

> [!IMPORTANT]
> On Arch the packages are named `novid`, not `facelock`: the AUR `facelock`
> is an unrelated project. If an AUR helper replaced NovID with it, run
> `./install.sh` again to switch back; your PAM setup and enrolled faces are
> kept.

The ONNX models are downloaded and checked by SHA-256: YuNet and SFace from
[OpenCV Zoo](https://github.com/opencv/opencv_zoo), MiniFASNet from
[face-anti-spoofing](https://github.com/yakhyo/face-anti-spoofing).

> [!NOTE]
> Installing doesn't turn face authentication on anywhere. Open **NovID** to
> add your face, then choose where to use it.

### Uninstall

```sh
./install.sh --uninstall          # keeps enrolled faces and the config
./install.sh --uninstall --purge  # also deletes them
```

facelock is removed from `/etc/pam.d` first, so no PAM stack is left pointing
to a missing module. `pacman -R novid`, `dnf remove novid` and `apt remove facelock` do
the same, and `apt purge` also deletes the enrolled faces.

## Usage

**In the app:** open **NovID**, add your face (a short guided head turn), try
it with the live test, then turn on the places where you want it: sudo, the
login screen, polkit and the keyring.

**From a terminal:**

```sh
facelock enroll --label "Glasses"   # add a face
facelock list                       # enrolled faces
facelock verify                     # try it, as PAM would
facelock rename <id> "New label"
facelock remove <id>
```

**What you see:** while the camera looks for you, `sudo` and polkit prompts
show *Looking for your face…*, then *Face recognized ✓*, or the reason it
failed (*face not recognized*, *looks like a photo or a screen*…) before
asking for your password. The messages follow your language (English or
French). The GDM login and lock screen only show why it failed: GNOME keeps
each message on screen for at least 2 seconds before unlocking, so there the
unlock itself is the confirmation.

```text
$ sudo true
Looking for your face…
Face recognized ✓
```

## Configuration

All the settings live in `/etc/facelock/config.toml`. Every key is optional,
and [`dist/config.toml`](dist/config.toml) lists the defaults. The ones you are
most likely to change:

```toml
[camera]
device = "auto"      # or a stable path from /dev/v4l/by-path/
allow_rgb = false    # fall back to a regular webcam (weaker, see below)

[verify]
threshold = 0.7      # higher = stricter match
fast_threshold = 0.8 # two frames this similar are enough (faster unlock)
timeout_ms = 5000
max_failures = 5     # then wait cooldown_s seconds
cooldown_s = 30
min_real_score = 0.6 # colour webcams: photo/screen check (MiniFASNet)
```

### PAM module options

The app writes the `/etc/pam.d` lines for you. If you edit them by hand,
`pam_facelock.so` takes these options:

| Option | Effect |
| --- | --- |
| `quiet` | No messages. The messages are shown even when the application asks PAM for silence (sudo ≥ 1.9.16 does so by default with `pam_silent`), because you need to know the camera is waiting for you. |
| `debug` | More details in the system log (`journalctl -g pam_facelock`). |
| `keyring` | GDM only: hand the sealed password to `pam_gnome_keyring` after a match. |

## Security notes

> [!WARNING]
> Face recognition is weaker than a good password against someone who looks
> very much like you (a twin or a close sibling). Raise `threshold` to trade
> convenience for margin.

- With the keyring option, root on the running machine can unseal your login
  password. The sealed file is useless on another machine or boot chain.
- Regular (RGB) webcams are refused unless you allow them. They have no IR
  liveness: only [MiniFASNet](https://github.com/minivision-ai/Silent-Face-Anti-Spoofing),
  a learned check that refuses most photos and screens, stands in for it.
  They never unlock the keyring.

## Project layout

The commands, services and Debian packages keep the technical name
`facelock`; the Arch and Fedora packages are `novid` and `novid-gtk`.

| Path | What it is |
| --- | --- |
| `crates/facelock-core` | Camera capture, YuNet face detection, SFace embeddings, head pose, IR liveness, MiniFASNet photo check, enrollment and verification |
| `crates/facelockd` | System D-Bus service (polkit-guarded); manages the PAM files and the sealed keyring secret |
| `crates/pam-facelock` | `pam_facelock.so` |
| `crates/facelock-cli` | `facelock` command-line client |
| `gtk/` | `facelock-gtk`, the GTK4 / libadwaita app (Python) |
| `dist/` | systemd, D-Bus and polkit files, default config, Arch PKGBUILD, Debian and Fedora package builds |

## License

GPL-3.0-or-later. The ONNX models keep their own licenses: YuNet is MIT,
SFace and MiniFASNet are Apache-2.0.
