![Chiaki-pd Logo](gui/res/chiaking-logo.svg)

# Chiaki-pd

**Chiaki-pd** is an unofficial custom fork of **[chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)** (by Street Pea), originally forked from **[Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki)** (by Florian Märkl) — rebuilt with a modern **Obsidian / DualSense Spatial UI**, tuned GPU super-resolution upscaling (**NIS**, **RTX VSR**, **FSR**), and a Windows low-latency / anti-stutter streaming engine.

> **Upstream Credit:** Huge thanks to Street Pea & contributors for [chiaki-ng](https://github.com/chiaki-ng/chiaki-ng) and Florian Märkl for the original [Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki).

---

## Download & Play (Windows x64 — Ready to Play)

**[Download Latest Release](https://github.com/MonsieurKas/chiaki-pd/releases/latest)**

1. Go to **[Releases](https://github.com/MonsieurKas/chiaki-pd/releases)** and download `Chiaki-pd-v1.0.0-win64-portable.zip` (or `Chiaki-pd-v1.0.0-Setup-x64.exe` if listed).
2. If using the portable `.zip`, extract the entire folder anywhere on your PC (keep `Chiaki-pd.exe` together with `qml/` and the bundled `.dll` files).
3. Launch **`Chiaki-pd.exe`**, pair your PS5 or PS4 once, and start playing.

---

## What's New in Chiaki-pd (vs. upstream chiaki-ng)

- **Obsidian / DualSense Spatial UI:** Complete ground-up dark-glass Bento dashboard, 78px left dock rail, dynamic console-state ambient lighting, PS5 Control Center-style in-stream overlay, live pipeline telemetry, and 1-click upscaler/resolution controls right on the PlayStation Hub.
- **GPU Super-Resolution Upscaling:** Tuned **NVIDIA Image Scaling (NIS)** (`1080p → 2K QHD / 4K UHD`), **NVIDIA RTX Video Super Resolution (VSR)** AI upscaling, **AMD FSR 1.0**, and **FSRCNNX**.
- **Ultra-Low-Latency & Anti-Stutter Engine (Windows):**
  - Vulkan `VK_PRESENT_MODE_MAILBOX_KHR` tear-free low-latency swapchain presentation.
  - Windows **MMCSS (`avrt.dll`)** real-time `"Pro Audio"` / `"Games"` kernel thread scheduling + `1 ms` high-resolution system timer (`timeBeginPeriod(1)`).
  - `500 Hz` precise controller/DualSense polling (`Qt::PreciseTimer`) & faster WASAPI USB DualSense haptics initialization.
  - `4 MB` Takion UDP receive socket buffer, `256`-slot video reorder queue, zero per-packet `realloc`, hidden QML scene-graph wakeup elimination during gameplay, and `uint16_t` sequence-wraparound fix in congestion control.

---

## License & Disclaimer

Licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** (with OpenSSL exception), preserving all upstream copyrights and license files in [LICENSES/](LICENSES/).

This project is not endorsed or certified by Sony Interactive Entertainment LLC.
