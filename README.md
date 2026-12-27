# CreTsu

CreTsu is a cross-platform 2D digital illustration and frame-by-frame animation application developed by Conefox Studio using Godot Engine (GDScript).

## Overview

CreTsu provides a lightweight drawing and animation workflow with custom shaders, brush management, layer blending, timelapse recording, and built-in media tools for Android, Linux, and Windows. It is designed to run efficiently across desktop and mobile hardware while keeping a clean interface and modular GDScript codebase.

## Key Features

- **Drawing Engine**: Canvas rendering with pen stabilizer (`ct_stabilizer.gd`), bucket fill (`ct_bucket.gd`), liquify (`ct_liquify.gd`), smudge and retouch tools (`ct_retouch.gd`), vector-assisted shapes (`ct_shapes.gd`), selection masks (`ct_selection.gd`), transform tools (`ct_transform.gd`), pen pressure handling (`ct_pen.gd`), and a custom brush maker (`ct_brushmaker.gd`) inside `scripts/drawing/`[span_0](start_span)[span_0](end_span).
- **Brush Compatibility**: Supports Procreate (`.brush`, `.brushset`) importing via `ct_procreate.gd`, binary plist parsing via `ct_bplist.gd`, ibisPaint-related data helpers via `ct_ibis.gd`, and QR-based brush sharing via `ct_qr.gd`[span_1](start_span)[span_1](end_span).
- **Layers & Blending**: Full layer stack management (`ct_layer.gd`, `layer_panel.gd`, `layer_row.gd`) with clipping masks and GPU shaders for standard blend modes and filters (`assets/shaders/blend.gdshader`, `assets/shaders/clip.gdshader`, `assets/shaders/filters.gdshader`)[span_2](start_span)[span_2](end_span).
- **PSD & Image I/O**: Built-in PSD handler (`ct_psd.gd`), PNG layer export (`ct_layerpng.gd`), general file I/O utilities (`ct_io.gd`), path helpers (`ct_paths.gd`), and an internal file browser (`ct_browser.gd`)[span_3](start_span)[span_3](end_span).
- **Animation & Video**: Frame-by-frame animation bar (`anim_bar.gd`, `ct_anim.gd`) with audio sync (`ct_anim_audio.gd`), 720p timelapse recording and export (`ct_timelapse.gd`), video import (`ct_vimport.gd`), video quota checks (`ct_vquota.gd`), and muxing utilities (`ct_mux.gd`, `ct_video.gd`)[span_4](start_span)[span_4](end_span).
- **Asset Hub, Music & Ambience**: Integrated asset browser (`ct_assets.gd`), background music player and UI (`ct_music.gd`, `ct_music_ui.gd`), audio decoding (`ct_decode.gd`), and ambient audio mixer (`ct_ambient.gd`) inside `scripts/assets/`[span_5](start_span)[span_5](end_span).
- **Multi-language UI**: Localized interface via `scripts/ui/ct_i18n.gd` paired with home screen (`ct_home.gd`), gallery (`gallery.gd`), drafts (`ct_drafts.gd`), floating reference window (`ct_reference.gd`), onboarding flow (`ct_onboarding.gd`), interactive tutorial (`ct_tutorial.gd`), custom controls (`ct_slider.gd`, `ct_vslider.gd`, `ct_switch.gd`, `ct_wheel.gd`), and customizable settings (`settings_dialog.gd`)[span_6](start_span)[span_6](end_span).
- **Android Notification Addon**: Custom Godot export plugin (`addons/cretsu_notify/export_plugin.gd`, `plugin.cfg`, `plugin.gd`) and Java notification receiver (`NotifHelper.java`, `NotifReceiver.java`)[span_7](start_span)[span_7](end_span).
- **Diagnostics & Performance**: Built-in performance helpers (`ct_perf.gd`), watchdog (`ct_watchdog.gd`), incident logging (`ct_incident.gd`), signature verification (`ct_signature.gd`), and cache management (`ct_cache.gd`)[span_8](start_span)[span_8](end_span).

## Tech Stack

- **Engine**: Godot Engine 4.x (GDScript)[span_9](start_span)[span_9](end_span)
- **Shaders**: Godot Shading Language (`.gdshader`)[span_10](start_span)[span_10](end_span)
- **Typography**: Inter (Regular and SemiBold, SIL Open Font License)[span_11](start_span)[span_11](end_span)
- **Platform Plugin**: Java (`NotifHelper.java`, `NotifReceiver.java`) for Android notifications[span_12](start_span)[span_12](end_span)
- **Media Assets**: SVG UI/blend icons (`assets/icons/`), MP3/BIN sound effects (`assets/sfx/`), and OGV video assets (`assets/intro_bg.ogv`, `assets/splash/splash.ogv`)[span_13](start_span)[span_13](end_span)

<details>

<summary>Project Structure</summary>


```text
.
├── addons/
│   └── cretsu_notify/       # Android notification plugin & Java sources
├── assets/
│   ├── brushes/             # Brush info and metadata
│   ├── fonts/               # Inter Regular & SemiBold (OFL)
│   ├── icons/               # SVG UI and blend-mode icons
│   ├── sfx/                 # Notification & battery audio effects
│   ├── shaders/             # blend.gdshader, clip.gdshader, filters.gdshader
│   ├── splash/              # Splash video (splash.ogv)
│   └── *.png / *.ogv        # App icons, logo, watermark, intro background
├── LICENSES/
│   └── ProCraft-MIT.txt     # ProCraft MIT license reference
├── scripts/
│   ├── assets/              # Asset hub, ambient audio, decoder, music UI
│   ├── data/                # I/O, PSD, Procreate, QR, video, store, settings
│   ├── drawing/             # Canvas, brushes, filters, liquify, shapes, timelapse
│   └── ui/                  # Main UI, gallery, layers, color, animation, i18n
├── Engine.md
├── LICENSE
├── main.tscn
├── project.godot
├── secrets.example.cfg
└── splash.tscn
</details>

<details>

<summary>Setup & Export Guide</summary>

This guide explains how to set up, configure, run, and export the CreTsu source code locally using Godot Engine.

Prerequisites

Godot Engine 4.x (matching the version noted in Engine.md and project.godot).  
Git (optional, if cloning from a repository).
Android Build Requirements (only if exporting to Android): Android SDK, OpenJDK 17, and Godot Android Export Templates.

Prepare the Project
Extract the source code archive (or clone the repository) into a dedicated folder, for example CreTsu/.
Copy secrets.example.cfg to secrets.cfg (or follow the key names expected by the app).  
Fill in your local keys if needed and keep secrets.cfg excluded from version control (.gitignore).  

Open in Godot Engine
Launch Godot Engine and click Import in the Project Manager.

Select project.godot and click Import & Edit.  
Wait for Godot to re-import all assets, including fonts (assets/fonts/Inter-*.ttf), icons (assets/icons/*.svg), shaders (assets/shaders/*.gdshader), sound effects (assets/sfx/), and videos (assets/splash/splash.ogv, assets/intro_bg.ogv).  

Verify Scenes and Plugins
Check Project -> Project Settings -> Application -> Run to verify the main scene (splash.tscn or main.tscn).  
Check Project -> Project Settings -> Plugins and ensure cretsu_notify (addons/cretsu_notify/plugin.cfg) is enabled if building for Android with notification support.  

Run Locally
Press F5 (or click Play) to run from the configured main scene.
Press F6 to test an individual scene (main.tscn or splash.tscn).  

Exporting
Windows / Linux: Open Project -> Export, install matching Export Templates, add a Windows Desktop or Linux/X11 preset, set the export path, and click Export Project.

Android: Install the Android Build Template via Project -> Install Android Build Template, confirm addons/cretsu_notify/export_plugin.gd and its Java files (NotifHelper.java, NotifReceiver.java) are active, configure the Package Name, App Icon (assets/icon.png, assets/icon_fg.png, assets/icon_bg.png), permissions, and Keystore, then export .apk or .aab.  
Replacing Branding Assets (For Forks)
If you fork this project for your own app, replace these files in place (keeping the same filenames or updating references in Godot):
assets/icon.png and assets/icon_192.png  
assets/icon_bg.png and assets/icon_fg.png  
assets/logo_wide.png  
assets/watermark.png  
assets/default_cover_sheet.png (and let Godot re-import assets/default_cover_sheet.png.import)  
Common Troubleshooting
Missing .import or .uid errors: Delete the hidden .godot/ folder and reopen project.godot so Godot regenerates the cache cleanly.  
Shader compilation errors: Confirm your Godot Engine version matches the version specified in Engine.md and project.godot.  
Android notification plugin issues: Verify that cretsu_notify is enabled in Project Settings -> Plugins and that Gradle Build is enabled in your Android export preset.  

</details>

<details>

<summary>License</summary>

The source code of CreTsu is licensed under the MIT License. See the LICENSE file for the full text.  
Branding & Artwork Assets Exception
The following assets are NOT covered by the MIT License and remain All Rights Reserved (Copyrighted) by Conefox Studio / Hikaru Rationatsu:
CreTsu icons and logos (assets/icon.png, assets/icon_192.png, assets/icon_bg.png, assets/icon_fg.png, assets/logo_wide.png, assets/watermark.png, and related .import files)  
Default cover sheet (assets/default_cover_sheet.png and assets/default_cover_sheet.png.import)  
Limited Permission for Forks & Source Code Builds
These files are permitted to remain included in the repository and in forks solely so that the project, splash screen, and default scenes load without missing-asset errors.
Users who fork this repository are allowed and encouraged to replace these files with their own custom branding or artwork if needed for their own builds or derivative projects.
You may not redistribute, resell, or use the official CreTsu logos, icons, or default_cover_sheet.png independently as your own brand identity.  
Third-Party Notices
Portions and references from ProCraft are licensed under the MIT License (LICENSES/ProCraft-MIT.txt).  
The Inter font family (assets/fonts/Inter-Regular.ttf, assets/fonts/Inter-SemiBold.ttf) is licensed under the SIL Open Font License (assets/fonts/Inter-OFL.txt).  

</details>

Links
Developer: Conefox Studio / Hikaru Rationatsu
Privacy Policy: https://rationatsu.base44.app/CreTsu/PVPolicy
Release Page: https://rationatsu-art.itch.io/cretsu