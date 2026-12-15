# Basic PAYE Tools does not open on a Mac

HMRC's Basic PAYE Tools for Mac has two parts. The window that you see does not
open after some macOS updates. The part that does the payroll work still
works. See [how it works](../how-it-works.md).

## What to do

1. **Do not uninstall Basic PAYE Tools.** HMRC warns that you can lose payroll
   data. Your data is in the `HMRC` folder in your home folder
   (`~/HMRC/payetools-rti`), not in the app.
2. **Make a copy of that folder** before you change anything.
3. **Install [PAYE Launcher](../../README.md#install).** It starts the payroll
   part for you and shows Basic PAYE Tools in its own window.
4. If you cannot use PAYE Launcher, use
   [HMRC's workaround](rti-runserver-terminal-commands.md).

## Check the issues page

HMRC lists known problems and the steps to take on its
[service availability and issues page](https://www.gov.uk/government/publications/basic-paye-tools-service-availability-and-issues/basic-paye-service-availability-and-issues).

PAYE Launcher is not made or supported by HMRC. For questions about payroll,
calculations or submissions, contact HMRC.
