# Changes

Versions are release dates (UTC).

## Next release

- New: PAYE Launcher tells you when a newer Basic PAYE Tools is on GOV.UK. It
  checks about once a day and tells you once for each version. **Check for
  Basic PAYE Tools Updates…** checks now.
- New: PAYE Launcher updates itself with [Sparkle](https://sparkle-project.org).
  It asks before it installs a new version, and it checks the signature of the
  download. **Check for PAYE Launcher Updates…** checks now. **Check for
  Updates Automatically** turns the daily checks off. Install this version
  from the DMG once; the versions before it cannot update themselves.
- New: PAYE Launcher remembers the newest Basic PAYE Tools version that opened
  your data, and warns you before it opens the data with an older copy.
- New: when a newer Basic PAYE Tools starts for the first time, PAYE Launcher
  makes HMRC's automatic backup first, before the database can change.
- New: guides for people whose Basic PAYE Tools does not open.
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
