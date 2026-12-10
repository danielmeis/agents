# Client App Security

Use when building or reviewing native or hybrid apps (iOS, Android, React Native), or the API endpoints those apps call.

## App-facing API

- The app is untrusted. Enforce authorization and entitlements on the server for every request; hiding a screen or button in the app is not a control.
- Support per-device token revocation and short-lived access tokens with rotating refresh tokens, so a lost device or a stolen token can be cut off.
- Installed apps keep calling old API versions. Version the API, and be able to reject versions with known security flaws.
- Do not return fields to the app that the user should not see; the app can be inspected and its traffic read.

## Storage and secrets

- Store tokens in the Keychain (iOS) or Keystore (Android); in React Native use a secure-storage library, not `AsyncStorage`. Never use `UserDefaults` or plain shared preferences for tokens.
- Do not ship secrets, API keys with write scope, or staging endpoints in the bundle or in OTA updates. Anything in the binary can be extracted.

## Deep links and WebViews

- Deep links and universal or app links: validate and allowlist the host, path, and parameters before navigating or fetching.
- `WKWebView` script message handlers and `postMessage`: verify the frame origin and validate the message schema before acting. Do not expose privileged native actions to arbitrary web content.
- Android: do not export activities, services, or receivers that do not need to be, and validate intent extras from other apps.

## Transport

- Do not weaken App Transport Security (iOS) or allow cleartext traffic (Android) without a documented reason.

*Last Updated: 2026-12-10*
