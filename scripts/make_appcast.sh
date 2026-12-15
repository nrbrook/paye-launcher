#!/bin/bash
# Writes appcast.xml for one release: the file that Sparkle in PAYE Launcher reads.
# It signs the DMG with the private EdDSA key and lists that DMG as the update.
#
# Usage: scripts/make_appcast.sh DMG VERSION OUT_FILE
# The private key comes from the file in SPARKLE_PRIVATE_KEY_FILE (from
# Sparkle's generate_keys -x). Never put the key in the repository.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
DMG="${1:?DMG}"
VERSION="${2:?VERSION}"
OUT="${3:?OUT_FILE}"
: "${SPARKLE_PRIVATE_KEY_FILE:?}"

SIGN_UPDATE="$REPO/.build/artifacts/sparkle/Sparkle/bin/sign_update"
[ -x "$SIGN_UPDATE" ] || { echo "No sign_update at $SIGN_UPDATE (run swift package resolve)" >&2; exit 1; }

# CFBundleVersion: the same number that scripts/package_app.sh puts in the app.
IFS=. read -r year month day number <<< "$VERSION"
BUILD="$(printf '%04d%02d%02d%02d' "$((10#$year))" "$((10#$month))" "$((10#$day))" "$((10#${number:-1}))")"

# Prints: sparkle:edSignature="..." length="..."
signature="$("$SIGN_UPDATE" --ed-key-file "$SPARKLE_PRIVATE_KEY_FILE" "$DMG")"
case "$signature" in
  *'sparkle:edSignature="'*'length="'*) ;;
  *) echo "sign_update did not give a signature" >&2; exit 1 ;;
esac

TAG="v$VERSION"
BASE="https://github.com/nrbrook/paye-launcher/releases"
cat > "$OUT" << XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>PAYE Launcher</title>
    <link>https://github.com/nrbrook/paye-launcher</link>
    <item>
      <title>PAYE Launcher $VERSION</title>
      <pubDate>$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$BASE/tag/$TAG</sparkle:fullReleaseNotesLink>
      <enclosure url="$BASE/download/$TAG/$(basename "$DMG")" $signature type="application/octet-stream"/>
    </item>
  </channel>
</rss>
XML
xmllint --noout "$OUT"
echo "Wrote $OUT for $VERSION (build $BUILD)"
