# Release checklist

## Project and builds

- [ ] Open the project with Godot 4.8 and confirm the project starts at the splash screen.
- [ ] Install the matching Godot export templates.
- [ ] Export Web with the `Web` preset and serve the output over HTTP/HTTPS.
- [ ] Configure repository Pages source to GitHub Actions and verify the deployed `web-dist/` site loads its HTML, JavaScript, WebAssembly, and PCK files.
- [ ] Test the deployed page on desktop and mobile browsers, including touch controls, save persistence, sharing, and the support link.
- [ ] Confirm the Web splash shows the support button once, opens only after a tap, and never blocks Play.
- [ ] Export Android with the `Android` preset on a machine with the Android SDK and Java 17 installed.
- [ ] Confirm Android has no support button, support URL, or `support_link_web` custom feature.
- [ ] Build a signed Android App Bundle for Google Play with the publisher's release key. The committed preset currently writes a development APK.
- [ ] Replace the draft package ID if the publisher does not own `com.ameentechie.khudaiking`.
- [ ] Do not commit release signing keys or passwords.

## Ads and privacy

- [ ] Keep Google's test app and ad IDs in development builds.
- [ ] Before production, set `General/is_real=true` in `addons/AdmobPlugin/android_export.cfg`, fill `Release/app_id` and `Release/rewarded_id` with the publisher's real IDs, then verify the build uses those production IDs and shows no demo ads.
- [ ] Publish the required AdMob privacy and consent messages, then test fresh install, accepted, declined, unavailable network, and returning-user flows in each relevant region.
- [ ] Verify the privacy-options entry point when the UMP SDK says it is required.
- [ ] Confirm rewarded ads are only offered from result screens after Level 3, require an explicit tap, and award coins once per completed run.
- [ ] Confirm no forced ads appear in Levels 1–3.
- [ ] Replace the privacy-policy placeholders, host the policy at a public HTTPS URL, link it in the app and store listing, and submit accurate Play Console Data safety answers.
- [ ] Confirm audience/age rating and ad settings, including child-directed treatment if applicable.
- [ ] Review the exact SDK version's data practices and every ad partner enabled in the publisher account.

## Game and device checks

- [ ] Play all ten levels through win, timeout, retry, next level, pause, and home paths.
- [ ] Check save persistence, level unlocks, stars, coins, garage purchases, and settings after app restart.
- [ ] Confirm every owned garage horn has a distinct sound and the in-game horn control respects the sound setting.
- [ ] Check touch controls and landscape layout on a small low-end Android phone and a larger phone/tablet.
- [ ] Check keyboard and mouse controls in desktop Godot and touch/mouse controls in the Web build.
- [ ] Switch through English, Hindi, Malayalam, and Arabic. Verify glyph coverage, line breaks, readable text, and right-to-left Arabic alignment on real devices and browsers.
- [ ] Verify vibration preference, hardware vibration, and behavior when the device has no vibrator.
- [ ] Test sharing from a browser with Web Share and from one without it; test Android clipboard behavior.
- [ ] Profile frame time, memory, and loading on low-end target hardware; reduce soil-block count or effect bursts if needed.
- [ ] Review the original vector illustrations on target devices, replace any art that does not meet the publisher's final quality bar, and test the procedural audio mix on low-end devices.
- [ ] Check the final build for third-party trademarks or logos in art, UI, screenshots, and store media.

## Store materials

- [ ] Use [the store description](store-description.md) as the copy draft and update claims to match the release build.
- [ ] Capture original screenshots and a trailer from the final build in each required listing language.
- [ ] Add the hosted privacy policy URL and complete age rating, ads declaration, and Data safety form.
- [ ] Test the signed release build, not only the editor or debug APK.
- [ ] Keep a record of the final build version, package ID, SDK/plugin versions, test devices, and approval results.
