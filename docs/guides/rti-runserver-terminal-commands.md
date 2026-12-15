# HMRC's Terminal commands for Basic PAYE Tools

When the Basic PAYE Tools window does not open, HMRC's workaround starts the
payroll part (the server) in Terminal, and you use it in your web browser.
The command is `rti runserver 46729`, run from the `rti` program inside
Basic PAYE Tools. You keep the Terminal window open, and you stop the server
with Control-C when you finish.

## What the command does

- `rti` is the server program in `Basic PAYE Tools.app`, in
  `Contents/Helpers/rti.app/Contents/MacOS`.
- `runserver 46729` starts the web server on port 46729 of your own Mac.
  You open `http://127.0.0.1:46729/` in a browser.
- HMRC's own window runs more steps than this command: `startdb` (prepares the
  database), `updatecheck`, and `autobackup` when you quit. The workaround
  skips them.

## What PAYE Launcher does for you

PAYE Launcher runs the same steps as HMRC's window (`startdb`, `updatecheck`,
`runserver`), shows the pages in its own window, warns you about submissions
that are not sent, and makes the automatic backup when you quit. You do not use
Terminal.

If PAYE Launcher says that Basic PAYE Tools is already running, a server that
you started in Terminal is still open. Close it, then click **Try Again**.
