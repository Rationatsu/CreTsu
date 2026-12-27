# CreTsu Source Code Setup Guide

This guide explains how to set up, configure, run, and export the CreTsu source code locally using Godot Engine.

## 1. Prerequisites
- Godot Engine 4.x (matching the version noted in `Engine.md` and `project.godot`).
- Git (optional, if cloning from a repository).
- Android Build Requirements (only if exporting to Android):
  - Android SDK (API levels required by your Godot 4.x version)
  - OpenJDK 17
  - Godot Android Export Templates

## 2. Prepare the Project
1. Extract the source code archive (or clone the repository) into a dedicated folder, for example `CreTsu/`.
2. Copy the example configuration file and rename it for local use:
   - Copy `secrets.example.cfg` to `secrets.cfg` (or follow the key names expected by the app).
   - Fill in your local keys if needed. Keep `secrets.cfg` excluded from version control (`.gitignore`).

## 3. Open in Godot Engine
1. Launch Godot Engine.
2. Click **Import** in the Project Manager.
3. Browse to the project folder and select `project.godot`.
4. Click **Import & Edit**.
5. Wait for Godot to re-import all assets, including:
   - Fonts (`assets/fonts/Inter-*.ttf`)
   - Icons (`assets/icons/*.svg`)
   - Shaders (`assets/shaders/*.gdshader`)
   - Audio and video files (`assets/sfx/`, `assets/splash/splash.ogv`, `assets/intro_bg.ogv`)

## 4. Verify Scenes and Plugins
1. Check **Project -> Project Settings -> Application -> Run** to verify the main scene (`splash.tscn` or `main.tscn`).
2. Check **Project -> Project Settings -> Plugins** and ensure `cretsu_notify` (`addons/cretsu_notify/plugin.cfg`) is enabled if you plan to build for Android with notification support.

## 5. Run the Application Locally
- Press **F5** (or click the Play button) to run the project from the configured main scene.
- Press **F6** to test an individual scene (`main.tscn` or `splash.tscn`).

## 6. Exporting

### Windows / Linux
1. Go to **Project -> Export**.
2. Install the matching Godot Export Templates if not already installed.
3. Add a Windows Desktop or Linux/X11 preset.
4. Set the export path and click **Export Project**.

### Android
1. Install the Android Build Template via **Project -> Install Android Build Template**.
2. Confirm `addons/cretsu_notify/export_plugin.gd` and its Java files (`NotifHelper.java`, `NotifReceiver.java`) are included and active.
3. In **Project -> Export**, add an Android preset and configure:
   - Package Name
   - App Icon (`assets/icon.png`, `assets/icon_fg.png`, `assets/icon_bg.png`)
   - Permissions required by storage and notifications
   - Release or Debug Keystore
4. Click **Export Project** to build the `.apk` or `.aab`.

## 7. Replacing Branding Assets (For Forks)
The CreTsu icons, logos, and `assets/default_cover_sheet.png` are copyrighted and excluded from the MIT License. They are kept in the repository so the splash screen and default UI do not throw errors when first opened. If you fork this project for your own app, replace these files in place (keeping the same filenames or updating references in Godot):
- `assets/icon.png` / `assets/icon_192.png`
- `assets/icon_bg.png` / `assets/icon_fg.png`
- `assets/logo_wide.png`
- `assets/watermark.png`
- `assets/default_cover_sheet.png` (and let Godot re-import `default_cover_sheet.png.import`)

## 8. Common Troubleshooting
- **Missing `.import` or `.uid` errors:** Delete the hidden `.godot/` folder and reopen `project.godot` so Godot regenerates the cache cleanly.
- **Shader compilation errors:** Confirm your Godot Engine version matches the version specified in `Engine.md` and `project.godot`.
- **Android notification plugin issues:** Verify that `cretsu_notify` is enabled in **Project Settings -> Plugins** and that **Gradle Build** is enabled in your Android export preset.
