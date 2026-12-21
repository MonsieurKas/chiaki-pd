# Changelog

All notable changes to **Chiaki-pd** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [v1.1.3] - 2026-12-21

### Added
- **Home-Screen User Profile Switcher:** Replaced the PlayStation Hub header title with a clickable user profile switcher under `USER PROFILES` so you can switch between separate PSN accounts and paired consoles in one click.
- **Inline Add, Rename & Remove:** Add new profiles (with input validation), rename existing profiles inline (including setting a custom display label for `Default` without moving the base settings store), and remove non-default profiles with inline confirmation.

### Fixed
- **Profile Switching & Deletion Isolation:** Fixed `DeleteProfile` wiping the active profile's in-memory lists and leaking `hidden_hosts` into the deleted store, cleared stale `profiles` array entries on save, automatically switched to `Default` when deleting the active profile, cleared cached PSN hosts when switching between signed-in profiles, and fixed `emit hostsChanged()` ordering in `QmlBackend::profileChanged()`.

## [v1.1.2] - 2026-12-19

### Changed
- **Measured Auto-Optimize:** Clicking Auto now runs live capability tests (hardware decoder open, GPU 1080p→1440p scale timing, RTX VSR probe, CPU conversion bench, and path ping/jitter/loss) and applies stream, bitrate, and upscaler settings from those results.

## [v1.1.1] - 2026-12-06

### Added
- **Automatic Log Directory Cleanup:** Added startup and session-start pruning (`CleanupLogDirectory`) keeping at most 5 recent session logs, removing logs older than 14 days, capping the log directory at 25 MB, and capping individual session logs at 10 MB.

### Changed
- **Unified Auto-Optimize Modal:** Extracted `AutoOptimizeDialog.qml` into a shared `FocusScope` overlay used by both the PlayStation Hub and Settings (`Video & Upscaling`), removing Qt Material's light overlay backdrop.
- **Settings UI Alignment:** Rebuilt the `Controllers` tab with `SettingsCard`/`SettingsRow` (including a 2×2 `Dpad Regular/Touch Combo` grid), converted the `Keyboard` mapping grid to 2 centered columns with `C.Button`s to eliminate right-edge clipping, and fixed vertical label centering in `C.Button`, `Clear PSN Token`, and `Register New`.

### Fixed
- **White Flash on Auto-Optimize:** Guarded redundant `vSyncEnabledChanged`/`vulkanDeferredSwapChanged` emissions in `QmlSettings`, skipped redundant Vulkan swapchain recreation in `QmlMainWindow::updateVSync()`, and set a dark `#05070C` Win32 `HWND` erase/class brush to prevent white DWM flashes.

## [v1.1.0] - 2026-12-06

### Added
- **RTX Video Super Resolution (VSR) Zero-Copy Interop:** Added D3D11 to Vulkan shared NT texture handle interop (`d3d11vkinterop`), eliminating CPU readback overhead with HDR10 and full-range color metadata support.
- **Enhanced Libplacebo Shader & Upscaling Pipeline:** Added CfL Chroma Reconstruction (`CfL_Prediction.glsl`), `SSimDownscaler.glsl`, and AMD FidelityFX **CAS** sharpening (`CAS.glsl`); added dedicated upscale target texture / present renderer, quick upscaler dropdown in the PlayStation Hub, and improved modal `ComboBox` popup behavior.
- **One-Click Auto-Optimize:** Added automatic display/GPU-aware stream and upscaling optimization (`applyAutoOptimize`) accessible from the PlayStation Hub and Settings.
- **Unified Add Console & PSN Onboarding:** Redesigned console setup with `AddConsoleDialog`, updated `PSNLoginDialog` / `PSNTokenDialog`, LAN discovery rescan, PSN console discovery, auto-registration, and clean host removal.
- **Release & Branch Automation:** Upgraded `scripts/publish-release.ps1` for parameterized releases and added an automated Windows x64 GitHub Actions release workflow on `v*.*.*` tags.

### Changed
- **Input, Audio & Telemetry Improvements:** Batched controller state flushing and feedback timing refinements for smoother low-latency input; added audio output drift trimming in `StreamSession`; upgraded performance logger, live stats overlay, and swapchain/content-item resize handling.
- **Chiaki-pd Rebranding & Packaging:** Completed Chiaki-pd rebranding across desktop/AppStream metadata (`io.github.monsieurkas.Chiaki-pd`), icons/logos, Inno Setup script, and CMake version metadata (`1.1.0`).
- **Branch Structure:** Renamed branches to `production` (default) and `dev`.

## [v1.0.0] - 2026-11-28

### Added
- Initial **Chiaki-pd** Windows x64 release:
  - Complete **Obsidian / DualSense Spatial UI** revamp with `78px` left dock rail and Bento PlayStation Hub.
  - Tuned **NVIDIA Image Scaling (NIS)**, **NVIDIA RTX Video Super Resolution (VSR)**, **AMD FSR 1.0**, and **FSRCNNX** GPU super-resolution upscaling.
  - **Vulkan `VK_PRESENT_MODE_MAILBOX_KHR`** low-latency swapchain, **Windows MMCSS** real-time thread scheduling, **500 Hz** controller polling, and congestion sequence-wraparound fix.
