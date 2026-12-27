# Khudai King

Khudai King is a landscape 2D digging game prototype made with Godot 4.8 and GDScript. It uses original vector-style illustrations, a Compatibility renderer, small destructible soil blocks, local saves, and JSON level definitions.

## Run the project

1. Open `project.godot` in Godot 4.8.
2. Press **F5** to start at the splash screen.
3. Press **F6** to run the open scene.

The default desktop controls are **A/D** for the arm, **W/S** for the dipper, **Q/E** to curl or dump, and **Up/Down** to drive. On Web, drag either joystick with the mouse. On touch screens, hold the on-screen joysticks and drive buttons.

## Verify the project

Run the headless smoke check with Godot 4.8 to validate the ten level JSON files, the Play transition, mouse-driven joystick deadzone and release, drive buttons, Arabic menu and control alignment, compact landscape HUD spacing and load meter, localized missed-scoop reactions, digging streaks and rewards, truck loading and mission progress, result stars and actions, pause behavior, keyboard navigation, compact result layouts, save validation, and the four locale dictionaries:

```powershell
godot --headless --path . --script res://tests/gameplay_smoke.gd
```

## Gameplay loop

Dig blocks into the bucket, drive to the truck, lift the arm, then dump the load. The bucket holds 12 blocks and the truck holds 40. The nearest reachable block highlights, clods arc into the bucket, and the bucket kicks on contact. Accurate scoops earn a small capped coin bonus. Missed scoops get a short localized hint and a startled operator reaction, rate-limited so a held control does not spam the screen. Digging also gives floating callouts, camera shake with overscan, dust, and Android vibration. The HUD reflows on compact landscape screens and shows exact truck progress; the home screen shows the selected level, stars, and coins. Result panels feature three star slots and styled next, retry, home, and share actions. Level 1 gives contextual instructions for scooping, carrying, and dumping in all four languages. The wedding-car job adds a decorated rescue scene, a bounce, confetti, cheering guests, and a hero callout when the car is freed. Each job has a timer and truck target. Successful jobs award stars and coins. Garage horns can be sounded with the on-screen horn button; each owned horn has a distinct generated tone.

Keep scooping within 1.5 seconds to build a digging streak: every six blocks earns 3 bonus coins, up to 30 per job. The HUD shows progress toward the truck target. Full bucket dumps award an additional perfect-dump bonus. Procedural UI, digging, dumping, streak, success, and failure sounds are generated at runtime, so the package remains lightweight and requires no copyrighted audio assets.

## Included systems

- Ten JSON jobs in `data/levels/`.
- English, Hindi, Malayalam, and Arabic text in `data/locales/`, with Noto font fallbacks and right-to-left Arabic UI direction.
- Splash, home, level select, garage, settings, pause, gameplay, and result screens.
- Local progress, settings, selected level, skins, horns, stars, and coins in `user://khudai_king_save.json`.
- Optional Android rewarded ads after Level 3. Development builds use Google's demo app and rewarded-ad IDs, and the integrated UMP consent flow runs before ad requests.
- Production ad IDs are configured in `addons/AdmobPlugin/android_export.cfg`; the default stays on Google's demo IDs.
- A result share action. Web uses the browser share sheet when available and clipboard otherwise; Android copies the result text to the clipboard.
- Web-only support button on the opening screen. The Android export excludes its script and does not enable the `support_link_web` feature.
- Original vector app icon in `assets/images/ui/`, with a custom backhoe illustration on the splash and home screens.

## Export

Install the Godot 4.8 export templates. For Android, configure the Android SDK and Java 17 in Godot Editor Settings. The Android preset uses the Gradle build, includes 32-bit and 64-bit ARM, and has the AdMob plugin enabled.

On Windows, `tools/export_android.ps1` selects a compatible JDK, exports `build/android/KhudaiKing-debug.apk`, and can install it with `-Install`. Connect an Android phone with USB debugging enabled and accept its RSA prompt before using the install option. The first Gradle build needs network access to resolve Android dependencies.

```powershell
godot --headless --path . --editor --quit
godot --headless --path . --export-debug Web build/web/index.html
godot --headless --path . --export-debug Android build/android/KhudaiKing-debug.apk
```

Web output must be served from an HTTP or HTTPS server; opening `index.html` directly as a local file will not work in modern browsers. The export commands need the matching Godot 4.8 templates. Android also needs a working SDK/JDK and a network connection for Gradle dependencies. The current Web release is in `web-dist/`; Android APK/AAB files and local build caches are not committed.

## Deploy the Web release

The public GitHub Pages workflow deploys the release bundle in `web-dist/` whenever that folder changes on `main`. To refresh it with Godot 4.8, export the `Web` preset in release mode to `web-dist/index.html`, then commit the updated files. On the repository's first deployment, set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**. Android packages and local build caches are not part of the Web release.

## Project map

```text
addons/         Android AdMob plugin and license files
assets/fonts/   Noto fonts and SIL Open Font License notices
data/levels/    Ten job definitions in JSON
data/locales/   Four translation dictionaries
docs/           Store copy, privacy policy draft, release checklist
scenes/         Main and gameplay scenes
scripts/        Gameplay, UI, saves, localization, and Web support link
web-dist/       Release Web export served by GitHub Pages
```

## Current prototype limits

Vehicle, environment, truck, and UI illustrations are original in-engine vector art, but still need a final visual review and may need production art assets before release. Procedural gameplay and UI sounds are generated at runtime; the final mix still needs listening tests on target devices. Touch controls and Arabic shaping need real-device checks. See [the release checklist](docs/release-checklist.md) for the remaining publishing work.
