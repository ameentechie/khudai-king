# Khudai King Privacy Policy (draft)

**Effective date:** Replace before publication  
**Publisher:** Replace with the legal publisher name  
**Privacy contact:** Replace with a monitored email address  

This draft describes the current project configuration. The publisher must fill in the contact details, publish this text at a public HTTPS URL, and recheck it against the exact SDKs and settings in each release.

## Information handled by the game

Khudai King does not provide accounts, online leaderboards, or a game backend. Game progress, coins, settings, and cosmetic selections are stored locally on the device. The game does not send this local save data to a server operated by the publisher. Local data remains until the player clears the app's storage or uninstalls the app.

When a player chooses **Share Result**, the game prepares a short message containing the level, stars, and coins earned. The browser or device share feature, or the clipboard, handles that message. The player chooses whether and where to share it. The game does not upload the message to a publisher server.

## Optional Android advertising

The Android build includes the Google Mobile Ads SDK through the AdMob Godot plugin. A rewarded ad is optional, can be opened from a result screen after Level 3, and grants 50 in-game coins only after the ad SDK reports that the reward was earned. The game does not show forced ads in Levels 1–3.

The SDK may collect and share an IP address, product interactions such as app launches and taps, diagnostics, and device or account identifiers for advertising, analytics, and fraud prevention. Google describes these data practices in its [Google Mobile Ads SDK data disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure). Data is handled by Google and any ad partners enabled by the publisher, under their own privacy terms. Ad requests are made only after the SDK's consent status allows them; the app also exposes the SDK's privacy options when required.

The development build uses Google's test app ID and test rewarded-ad unit. Production ads must not be enabled until the publisher has configured its own AdMob app ID and ad unit, published the required privacy messages, and reviewed the final SDK's data disclosures.

## Web support link

The Web build has a small support button on the opening screen. It opens the Buy Me a Coffee website only when the player taps it. The Android build does not include the support link. Any information the player provides on the external support website is handled under that site's terms and privacy policy.

## Children and consent

The publisher must set the intended audience and age rating in each store. If the app is directed to children or a mixed audience, the publisher must configure the ad SDK's child-directed and age settings and confirm applicable consent requirements before release. The current project does not claim that an ad SDK alone makes the app compliant in every region.

## Security and changes

Local game data stays on the player's device. Advertising data sent by the Google Mobile Ads SDK is protected in transit according to Google's SDK documentation. This policy should be updated if the game adds analytics, accounts, cloud saves, other SDKs, or new data collection.

## Contact

For privacy questions, contact **[publisher privacy email]**. Replace this placeholder before publishing the policy or submitting the app to a store.
