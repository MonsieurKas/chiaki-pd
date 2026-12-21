<div align="center">

![Chiaki-pd Banner](gui/res/chiaki-pd-banner.svg)

<br/>

[![Latest Release](https://img.shields.io/badge/Release-v1.1.3-38BDF8?style=for-the-badge&logo=github)](https://github.com/MonsieurKas/chiaki-pd/releases/latest)
[![Platform](https://img.shields.io/badge/Platform-Windows%20x64-0070F3?style=for-the-badge&logo=windows)](https://github.com/MonsieurKas/chiaki-pd/releases/latest)
[![Renderer](https://img.shields.io/badge/Renderer-Vulkan%20%7C%20OpenGL-6366F1?style=for-the-badge)](https://github.com/MonsieurKas/chiaki-pd)
[![License](https://img.shields.io/badge/License-AGPL--3.0-10B981?style=for-the-badge)](LICENSES/)

**Chiaki-pd is a Windows x64 PlayStation Remote Play client featuring an Obsidian / DualSense Spatial UI, GPU super-resolution upscaling, and a low-latency streaming engine.**

[Download & Quick Start](#download--quick-start-windows-x64) · [What's New](#whats-new-in-chiaki-pd) · [GPU Upscaling](#gpu-super-resolution-upscaling) · [Shortcuts](#playstation-hub-shortcuts) · [Branches](#branches) · [Changelog](CHANGELOG.md)

</div>

---

## Overview

**Chiaki-pd** is an independent fork of **[chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)** (originally forked from [Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki)). We deeply admire and appreciate the incredible work the `chiaki-ng` team and contributors have built — Chiaki-pd wouldn't exist without their foundation.

Building on top of that work, **Chiaki-pd** takes its own direction by rethinking the UI/UX design from the ground up and focusing heavily on the **Windows x64** build — delivering a polished desktop experience, Windows-specific low-latency tuning, and modern GPU upscaling options.

---

## Download & Quick Start (Windows x64)

**[Download Latest Release (v1.1.3)](https://github.com/MonsieurKas/chiaki-pd/releases/latest)**

1. Go to **[Releases](https://github.com/MonsieurKas/chiaki-pd/releases/latest)** and download `Chiaki-pd-v1.1.3-win64-portable.zip` (or `Chiaki-pd-v1.1.3-Setup-x64.exe` if attached).
2. If using the portable `.zip`, extract the entire folder anywhere on your PC (**keep `Chiaki-pd.exe` together with `qml/` and the bundled `.dll` files**).
3. Launch **`Chiaki-pd.exe`**, pair your PS5 or PS4 once (via local network discovery or PSN Remote Play), and start streaming.

---

## What's New in Chiaki-pd

- **Obsidian / DualSense Spatial UI:**
  - Ground-up dark-glass Bento **PlayStation Hub** with a `78px` left dock rail and centered 2K/4K-balanced showcase layout.
  - Dynamic console-state ambient lighting (**Cobalt** active, **Amber** standby, **Sky** PSN Remote Play).
  - PS5 Control Center-style in-stream overlay, live pipeline telemetry, **Unified Add Console & PSN Onboarding** wizard, **Measured Auto-Optimize** (live decoder/GPU/network tests), and quick upscaler/resolution pills right on the Hub.
- **GPU Super-Resolution Upscaling:**
  - Tuned **NVIDIA Image Scaling (NIS)**, **NVIDIA RTX Video Super Resolution (VSR)** with **D3D11 → Vulkan zero-copy interop**, **AMD FSR 1.0**, and **FSRCNNX** targeting `1080p → 2K QHD / 4K UHD`.
  - **CfL Chroma Reconstruction**, **SSimDownscaler**, and **AMD FidelityFX CAS** sharpening in the `libplacebo` shader pipeline.
- **Windows Low-Latency & Anti-Stutter Engine:**
  - **Vulkan `VK_PRESENT_MODE_MAILBOX_KHR`** tear-free low-latency swapchain presentation.
  - **Windows MMCSS (`avrt.dll`)** real-time `"Pro Audio"` / `"Games"` thread scheduling combined with a `1 ms` system timer (`timeBeginPeriod(1)`).
  - **`500 Hz` precise controller polling** (`Qt::PreciseTimer`), batched controller state flushing, **audio output drift trimming**, and faster WASAPI USB DualSense haptics initialization.
  - **`4 MB` Takion UDP receive socket buffer**, **`256`-slot** video reorder queue, zero per-packet `realloc`, hidden QML scene-graph wakeup elimination during gameplay, and `uint16_t` sequence-wraparound fix in congestion control.

---

## GPU Super-Resolution Upscaling

Switch upscalers and target resolutions (`Auto`, `1080p`, `2K QHD`, `4K UHD`) directly from the **PlayStation Hub** or **Settings**:

| Upscaler | Technology | Best For |
| :--- | :--- | :--- |
| **NIS** | NVIDIA Image Scaling (`libplacebo`) | Crisp directional sharpening & spatial scaling (`1080p → 2K / 4K`) |
| **RTX VSR** | NVIDIA RTX Video Super Resolution | AI detail reconstruction & compression artifact removal on RTX GPUs |
| **FSR** | AMD FidelityFX Super Resolution 1.0 | Fast cross-vendor edge-adaptive spatial upscaling |
| **FSRCNNX** | Neural-network shader upscaling | Clean anime/UI edges and smooth texture reconstruction |
| **Native** | Standard / High-Quality presentation | Zero-overhead native resolution output |

---

## PlayStation Hub Shortcuts

| Input | Action |
| :--- | :--- |
| `Enter` | Connect & start stream on selected console |
| `←` / `→` (or `↑` / `↓`) | Switch selected console |
| `F2` / `R3` | Add manual host |
| `R1` / `PageDown` | Refresh PSN hosts |
| `PageUp` | Register / set console PIN |
| `F1` / `L3` | Create Steam shortcut |
| `Menu` | Open Settings |
| `Esc` | Quit Chiaki-pd |

---

## Branches

- **`production`** — Stable, release-ready snapshots (e.g. `v1.1.3`).
- **`dev`** — Active development branch for upcoming features and fixes.

---

## Support & Donations

You can support development directly from the **Donate** button in the top bar of Chiaki-pd, or scan the PayPal QR code below:

<details>
<summary>Show PayPal Donation QR Code</summary>

<br/>

<img src="gui/res/paypal_donate_qr.png" alt="PayPal Donate QR" width="180"/>

</details>

---

## License & Disclaimer

Licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** (with OpenSSL exception), preserving all upstream copyrights and license files in [LICENSES/](LICENSES/).

This project is not endorsed or certified by Sony Interactive Entertainment LLC.
