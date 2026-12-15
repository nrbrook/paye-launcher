# Basic PAYE Tools after Apple ends Rosetta

HMRC's Basic PAYE Tools server for Mac is an Intel program. On a Mac with
Apple Silicon (M1 or later) it runs through Apple's Rosetta translator. Apple
plans to end Rosetta support for most Intel apps from macOS 28 (autumn 2027).

## What to do now

- **Use PAYE Launcher with its built-in runtime** (the default). The built-in
  runtime runs HMRC's own, unchanged code natively on Apple Silicon and on
  Intel Macs, with no Rosetta. See [how it works](../how-it-works.md) and
  [the tests](../testing.md).
- Keep Basic PAYE Tools installed, and install each new version from GOV.UK.
  PAYE Launcher tells you when a new version is available.
- Make a copy of the `~/HMRC/payetools-rti` folder from time to time, and
  keep it away from your Mac too.

## Data safety

PAYE Launcher remembers the newest version of Basic PAYE Tools that opened your
data. If it finds an older copy, it warns you first, because an older copy may
not open newer data. When a newer version starts for the first time, PAYE
Launcher asks Basic PAYE Tools to make a backup first.
