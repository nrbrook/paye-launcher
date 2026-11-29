# Changes

Versions are release dates (UTC).

## Next release

- Fixed: with the built-in runtime, "Internal error" when you send an FPS or
  EPS. HMRC's copy of 4Suite-XML has small changes, and the built-in runtime
  now has the same changes. The comparison tests now check every Python
  module of these packages and the submission validation.

## 2026.11.27.2

- Fixed: the app in the 2026.11.27 DMG failed `codesign --verify --strict`.
  The DMG build now checks the app as it is in the DMG.

## 2026.11.27

- The DMG window shows an arrow from the app to the Applications folder.

## 2026.11.21

- First release.
- Opens the installed HMRC Basic PAYE Tools in a native window, with the same
  start-up, exit warning and automatic backup as HMRC's app.
- Universal built-in runtime (Python 2.7.16 and open-source libraries, arm64
  and x86_64) that runs HMRC's unchanged code without Rosetta. On by default;
  HMRC's own server is one menu item away.
- Offers to download Basic PAYE Tools from GOV.UK and install it when it is
  missing, after a check of HMRC's signed and notarised installer.
- PDF forms to Downloads, printing, zoom, and links to GOV.UK in the browser.
