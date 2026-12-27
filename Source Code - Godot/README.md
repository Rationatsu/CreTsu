CreTsu

CreTsu is a cross-platform 2D digital illustration and frame-by-frame animation application developed by Conefox Studio using Godot Engine (GDScript).

Overview

CreTsu provides a lightweight drawing and animation workflow with custom shaders, brush management, layer blending, timelapse recording, and built-in media tools for Android, Linux, and Windows.

Key Features

- **Drawing Engine**: Canvas rendering with pen stabilizer, bucket fill, liquify, smudge/retouch, shapes, selection, transform, and custom brush maker (`scripts/drawing/`).
- **Brush Compatibility**: Supports Procreate (`.brush`, `.brushset`), binary plist parsing, and ibisPaint-related data helpers (`ct_procreate.gd`, `ct_bplist.gd`, `ct_ibis.gd`, `ct_qr.gd`).
- **Layers & Blending**: Full layer stack management with clipping masks and GPU shaders for standard blend modes (`assets/shaders/blend.gdshader`, `clip.gdshader`, `filters.gdshader`).
- **PSD & Image I/O**: Built-in PSD handler, PNG layer export, and file browser utilities (`ct_psd.gd`, `ct_layerpng.gd`, `ct_io.gd`, `ct_browser.gd`).
- **Animation & Video**: Frame-by-frame animation bar with audio sync, 720p timelapse export, video import, and muxing support (`anim_bar.gd`, `ct_anim_audio.gd`, `ct_timelapse.gd`, `ct_video.gd`, `ct_mux.gd`).
- **Asset Hub, Music & Ambience**: Integrated asset browser, background music player, and ambient audio mixer (`scripts/assets/`).
- **Multi-language UI**: Localized interface via `scripts/ui/ct_i18n.gd` with home screen, gallery, drafts, reference window, onboarding, and customizable settings.
- **Android Notification Addon**: Custom Godot export plugin and Java notification receiver (`addons/cretsu_notify/`).


LICENSE

The **source code** of CreTsu is licensed under the **MIT License**. See the [`LICENSE`](LICENSE) file for the full text.

Branding & Artwork Assets Exception

The following assets are **NOT** covered by the MIT License and remain **All Rights Reserved (Copyrighted)** by Conefox Studio / Hikaru Rationatsu:

- CreTsu icons and logos (`assets/icon.png`, `assets/icon_192.png`, `assets/icon_bg.png`, `assets/icon_fg.png`, `assets/logo_wide.png`, `assets/watermark.png`, and related `.import` files)
- Default cover sheet (`assets/default_cover_sheet.png` and `assets/default_cover_sheet.png.import`)

**Limited Permission for Forks & Source Code Builds:**
- These files are permitted to remain included in the repository and in forks solely so that the project, splash screen, and default scenes load without missing-asset errors.
- Users who fork this repository are allowed and encouraged to **replace** these files with their own custom branding or artwork if needed for their own builds or derivative projects.
- You may **not** redistribute, resell, or use the official CreTsu logos, icons, or `default_cover_sheet.png` independently as your own brand identity.

 Third-Party Notices

- Portions and references from **ProCraft** are licensed under the MIT License (`LICENSES/ProCraft-MIT.txt`).
- The **Inter** font family (`assets/fonts/Inter-Regular.ttf`, `assets/fonts/Inter-SemiBold.ttf`) is licensed under the SIL Open Font License (`assets/fonts/Inter-OFL.txt`).