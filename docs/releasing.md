# Releasing

## Make a release

1. Open **Actions > Release > Run workflow** on GitHub.
2. The workflow:
   - takes today's date (UTC) as the version (`2026.11.21`, then `2026.11.21.2`),
   - runs the unit tests,
   - builds the native runtime from the pinned sources, or takes it from the
     cache that CI on `main` made from the same sources, build scripts, SDK and
     compiler,
   - builds, signs and notarises the app and the DMG,
   - makes `appcast.xml`, which has the DMG's EdDSA signature (see "Updates of
     the app" below),
   - compares the runtime in the signed DMG with HMRC's own server, on arm64
     and on x86_64 (in Rosetta), in two jobs at the same time,
   - if all checks pass, makes a build provenance attestation,
   - creates the tag `v<version>` and the GitHub release with the DMG, its
     SHA-256 and `appcast.xml`.

If the signing secrets are missing, the workflow makes an ad-hoc signed build
and creates the release as a **draft**.

## Signing secrets

Create a GitHub environment called `release` (Settings > Environments). You
can require approval for it. Add these secrets to it:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12_BASE64` | Your "Developer ID Application" certificate and private key, exported from Keychain Access as a `.p12`, then `base64 -i cert.p12 \| pbcopy` |
| `DEVELOPER_ID_P12_PASSWORD` | The password of the `.p12` |
| `NOTARY_KEY_P8_BASE64` | An App Store Connect API key (Users and Access > Integrations > Team Keys, role "Developer"), as `base64 -i AuthKey_XXXX.p8 \| pbcopy` |
| `NOTARY_KEY_ID` | The key ID |
| `NOTARY_ISSUER_ID` | The issuer ID |

## Updates of the app

PAYE Launcher updates itself with [Sparkle](https://sparkle-project.org).
Sparkle needs an EdDSA key pair. This is a different key from the Developer ID
certificate. Make it once:

1. Build once so that Sparkle's tools exist: `swift package resolve`.
2. Run `.build/artifacts/sparkle/Sparkle/bin/generate_keys`. It keeps the
   private key in your login keychain and prints the public key.
3. Put the public key (one line) in `app/sparkle-public-key.txt` and commit it.
4. Run `.build/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle.key`,
   add the content of `sparkle.key` as the `release` secret
   `SPARKLE_PRIVATE_KEY`, and then delete `sparkle.key`. Keep a backup of the
   private key: an app can only accept updates that this key signs.

The app finds each release at
`https://github.com/nrbrook/paye-launcher/releases/latest/download/appcast.xml`.
The release workflow makes that file, but only for a signed build, with the
secret and the public key present. Draft releases are not "latest", so an
unsigned build is never offered.

To test updates, install an older release, make a new release, and choose
**Check for PAYE Launcher Updates…**.

## Signing details

- Release builds use the hardened runtime and a secure timestamp. The app has
  no extra entitlements and is not sandboxed (it must start the installed HMRC
  server).
- Every Mach-O file in the runtime is signed one by one. Sparkle's helper
  programs and Sparkle.framework are signed next, then the app. Sparkle's XPC
  services are removed, because the app is not sandboxed.
- Ad-hoc builds (local and pull requests) do not use the hardened runtime:
  without a Team ID, library validation refuses the runtime's own modules.
- The DMG is notarised and stapled.

## Update a runtime component

1. Change the version, URL and SHA-256 in `runtime/sources.sh`.
2. Run `make runtime compare`.
3. Open a pull request. CI builds and compares again.
