#!/bin/bash
# Compares the native runtime with HMRC's own server (in Rosetta on Apple Silicon).
#
# Both servers run side by side with separate temporary home folders, so your
# real Basic PAYE Tools data is never used. Fails if any result differs.
#
# Usage: runtime/tests/run_comparison.sh [RUNTIME_DIR]
#   RUNTIME_DIR  default: ~/Library/Caches/PAYELauncher/runtime-build/runtime
#   BPT_APP      default: /Applications/Basic PAYE Tools.app
#   RUNTIME_ARCH arm64 or x86_64: test that half of a universal runtime (x86_64 runs in Rosetta)
#   ENGINE       paye-launcher (default): RUNTIME_DIR is PAYE Launcher's runtime, which loads the installed Mac app's code.
#                linux-payload: RUNTIME_DIR is PayrollRTI's LinuxBuildRuntime, which runs HMRC's Linux build;
#                LINUX_PAYLOAD is the extracted build's rti.app/Contents/MacOS folder (it holds rti.linux).
#   NETPAY_YEARS tax years for the net pay estimator check (default "2025 2026"; "" skips it)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
RUNTIME="${1:-$HOME/Library/Caches/PAYELauncher/runtime-build/runtime}"
BPT_APP="${BPT_APP:-/Applications/Basic PAYE Tools.app}"
RTI_APP="$BPT_APP/Contents/Helpers/rti.app"
[ -x "$RTI_APP/Contents/MacOS/rti" ] || { echo "Basic PAYE Tools not found at $BPT_APP" >&2; exit 2; }
ENGINE="${ENGINE:-paye-launcher}"
case "$ENGINE" in
  paye-launcher)
    NATIVE_PYTHON="$RUNTIME/python/bin/python2.7" ;;
  linux-payload)
    NATIVE_PYTHON="$RUNTIME/bin/python2.7"
    LINUX_PAYLOAD="${LINUX_PAYLOAD:?set LINUX_PAYLOAD to the extracted Linux build (the folder with rti.linux)}"
    [ -f "$LINUX_PAYLOAD/rti.linux" ] || { echo "No rti.linux in $LINUX_PAYLOAD" >&2; exit 2; } ;;
  *) echo "ENGINE must be paye-launcher or linux-payload" >&2; exit 2 ;;
esac
[ -x "$NATIVE_PYTHON" ] || { echo "Native runtime not found at $RUNTIME" >&2; exit 2; }

TMP="$(cd "$(mktemp -d)" && pwd -P)"
NATIVE_HOME="$TMP/native-home"
HMRC_HOME="$TMP/hmrc-home"
OUT="${OUT:-$TMP/results}"
mkdir -p "$NATIVE_HOME" "$HMRC_HOME" "$OUT"
PIDS=()
PORTS=()
# Stops the servers. They run in subshells, so also stop whatever listens on their ports.
stop_servers() {
  local pid port
  for pid in "${PIDS[@]:-}"; do [ -n "$pid" ] && kill "$pid" 2>/dev/null || true; done
  for port in "${PORTS[@]:-}"; do
    [ -n "$port" ] || continue
    for pid in $(lsof -t -iTCP:"$port" -sTCP:LISTEN 2>/dev/null); do kill "$pid" 2>/dev/null || true; done
  done
  wait 2>/dev/null || true
  PIDS=()
  PORTS=()
}
trap stop_servers EXIT

ARCH_PREFIX=()
if [ -n "${RUNTIME_ARCH:-}" ]; then ARCH_PREFIX=(arch "-$RUNTIME_ARCH"); fi
native_rti() {
  if [ "$ENGINE" = linux-payload ]; then
    # The same command and environment as PayrollRTI's BPTInstallation.command(_:) for the Linux engine.
    (cd "$LINUX_PAYLOAD" && HOME="$NATIVE_HOME" BPT_REHOST_PAYLOAD="$LINUX_PAYLOAD" PYTHONHOME="$RUNTIME" PYTHONNOUSERSITE=1 \
      PYTHONUNBUFFERED=1 ${ARCH_PREFIX[@]+"${ARCH_PREFIX[@]}"} "$NATIVE_PYTHON" -S -B "$RUNTIME/rti" "$@")
  else
    HOME="$NATIVE_HOME" BPT_RTI_APP="$RTI_APP" ${ARCH_PREFIX[@]+"${ARCH_PREFIX[@]}"} "$NATIVE_PYTHON" -S -E -B -u "$RUNTIME/bpt_native_boot.py" "$@"
  fi
}
hmrc_rti() {
  (cd "$RTI_APP/Contents/MacOS" && HOME="$HMRC_HOME" PYTHONUNBUFFERED=1 ./rti "$@")
}
free_port() { python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
# shellcheck disable=SC2329 # called through check()
wait_ready() {  # port seconds
  local end=$((SECONDS + $2))
  while [ "$SECONDS" -lt "$end" ]; do
    [ "$(curl -s -m 3 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$1/")" != "000" ] && return 0
    sleep 0.5
  done
  return 1
}

failures=0
check() {  # name, then the command
  local name="$1"; shift
  if "$@"; then echo "PASS: $name"; else echo "FAIL: $name"; failures=$((failures + 1)); fi
}

echo "Basic PAYE Tools: $(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$BPT_APP/Contents/Info.plist")"
if [ "$ENGINE" = linux-payload ]; then
  echo "Engine: HMRC's Linux build at $LINUX_PAYLOAD"
  echo "Runtime: $(tr '\n' ';' < "$RUNTIME/VERSION" 2>/dev/null), testing: ${RUNTIME_ARCH:-$(uname -m)}"
else
  echo "Runtime: $(head -2 "$RUNTIME/BUILD-INFO.txt" 2>/dev/null | tail -1), testing: ${RUNTIME_ARCH:-$(uname -m)}"
fi
echo "Work folder: $TMP"

n=0; native_rti startdb > "$OUT/native-startdb.log" 2>&1 || n=$?
h=0; hmrc_rti startdb > "$OUT/hmrc-startdb.log" 2>&1 || h=$?
check "startdb exit codes (native $n, HMRC $h)" test "$n" = 0 -a "$h" = 0
sqlite3 "$NATIVE_HOME/HMRC/payetools-rti/sqlite3.db" .dump > "$OUT/native.sql"
sqlite3 "$HMRC_HOME/HMRC/payetools-rti/sqlite3.db" .dump > "$OUT/hmrc.sql"
if [ "$ENGINE" = linux-payload ]; then
  # startdb copies the blank database that HMRC puts in each build. HMRC made the Mac and Linux ones separately:
  # the times of the migrations differ, and so does the letter case of column types in some CREATE TABLE lines.
  # shellcheck disable=SC2329 # called through check()
  cross_build_sql() {
    sed -E "/^INSERT INTO south_migrationhistory /s/'[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:.]+'\);$/'TIME');/" "$1" |
      awk '/^CREATE TABLE/ { print tolower($0); next } { print }'
  }
  # shellcheck disable=SC2329 # called through check()
  same_blank_database() { cmp -s <(cross_build_sql "$OUT/native.sql") <(cross_build_sql "$OUT/hmrc.sql"); }
  check "blank database content (without migration times and the letter case of CREATE TABLE)" same_blank_database
else
  check "blank database content" cmp -s "$OUT/native.sql" "$OUT/hmrc.sql"
fi
if [ "$ENGINE" = linux-payload ]; then
  # This engine loads all Python from HMRC's Linux zip, so compare that with the Mac app's code.
  check "Python modules of the Linux build are the Mac build's" "$NATIVE_PYTHON" -S -E -B \
    "$HERE/compare_payloads.py" "$LINUX_PAYLOAD/rti.linux" "$RTI_APP/Contents/Resources/lib/python2.7"
else
  check "Python modules of the native packages are HMRC's" ${ARCH_PREFIX[@]+"${ARCH_PREFIX[@]}"} "$NATIVE_PYTHON" -S -E -B \
    "$HERE/compare_modules.py" "$RUNTIME/python/lib/python2.7/bpt-native" "$RTI_APP/Contents/Resources/lib/python2.7"
fi

NATIVE_PORT="$(free_port)"
HMRC_PORT="$(free_port)"
PORTS=("$NATIVE_PORT" "$HMRC_PORT")
start=$SECONDS
native_rti runserver "$NATIVE_PORT" > "$OUT/native-server.log" 2>&1 & PIDS+=($!)
check "native server starts" wait_ready "$NATIVE_PORT" 120
echo "Native server answered after $((SECONDS - start)) s"
start=$SECONDS
hmrc_rti runserver "$HMRC_PORT" > "$OUT/hmrc-server.log" 2>&1 & PIDS+=($!)
check "HMRC server starts" wait_ready "$HMRC_PORT" 300
echo "HMRC server answered after $((SECONDS - start)) s"

check "pages and static files" python3 -I "$HERE/compare_crawl.py" --native-port "$NATIVE_PORT" --hmrc-port "$HMRC_PORT" \
  --native-home "$NATIVE_HOME" --hmrc-home "$HMRC_HOME" --out "$OUT/crawl"
for year in ${NETPAY_YEARS-2025 2026}; do
  check "net pay estimator $year" python3 -I "$HERE/compare_netpay.py" --native-port "$NATIVE_PORT" --hmrc-port "$HMRC_PORT" --year "$year"
done

echo "execfile('$HERE/irmark_probe.py')" | native_rti shell 2>&1 | grep -E '^(>>> )?(IRMARK|MISC)' | sed 's/^>>> //' > "$OUT/native-irmark.txt"
echo "execfile('$HERE/irmark_probe.py')" | hmrc_rti shell 2>&1 | grep -E '^(>>> )?(IRMARK|MISC)' | sed 's/^>>> //' > "$OUT/hmrc-irmark.txt"
if [ "$ENGINE" = linux-payload ]; then
  # The last MISC value is sys.maxunicode. HMRC's Linux Python has 4-byte Unicode strings and its Mac Python
  # 2-byte ones, and the runtime for the Linux build follows the Linux build.
  # shellcheck disable=SC2329 # called through check()
  same_irmark_output() {
    cmp -s <(sed -E '/^MISC /s/ [0-9]+$//' "$OUT/native-irmark.txt") <(sed -E '/^MISC /s/ [0-9]+$//' "$OUT/hmrc-irmark.txt")
  }
  check "IRmark output (without sys.maxunicode)" same_irmark_output
  check "sys.maxunicode is that of HMRC's Linux build" test "$(awk '/^MISC / { print $NF }' "$OUT/native-irmark.txt")" = 1114111
else
  check "IRmark output" cmp -s "$OUT/native-irmark.txt" "$OUT/hmrc-irmark.txt"
fi
count="$(awk '/^IRMARK_COUNT/ {print $2}' "$OUT/native-irmark.txt")"
check "IRmarks made (${count:-0} of 48; EYU is not accepted by HMRC any more)" test "${count:-0}" -ge 36

echo "execfile('$HERE/validation_probe.py')" | native_rti shell 2>&1 | grep -E '^(>>> )?VALIDATION' | sed 's/^>>> //' > "$OUT/native-validation.txt"
echo "execfile('$HERE/validation_probe.py')" | hmrc_rti shell 2>&1 | grep -E '^(>>> )?VALIDATION' | sed 's/^>>> //' > "$OUT/hmrc-validation.txt"
check "submission validation output" cmp -s "$OUT/native-validation.txt" "$OUT/hmrc-validation.txt"
count="$(awk '/^VALIDATION_COMPLETED/ {print $2}' "$OUT/native-validation.txt")"
check "submission validations completed (${count:-0} of 99)" test "${count:-0}" = 99

stop_servers
n=0; native_rti autobackup > "$OUT/native-autobackup.log" 2>&1 || n=$?
h=0; hmrc_rti autobackup > "$OUT/hmrc-autobackup.log" 2>&1 || h=$?
check "autobackup (native $n, HMRC $h)" test "$n" = 0 -a "$h" = 0
check "backup file made" test -n "$(ls "$NATIVE_HOME/HMRC/payetools-rti/backups/" 2>/dev/null)"

echo
if [ "$failures" = 0 ]; then echo "All comparisons passed."; else echo "$failures comparison(s) failed. Results: $OUT"; fi
exit "$failures"
