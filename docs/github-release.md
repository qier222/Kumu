# Sparkle + GitHub Releases Guide

Kumu uses [Sparkle](https://sparkle-project.org/) for in-app macOS updates, backed directly by **GitHub Releases** and automated via **GitHub Actions**.

## How It Works

1. **In-App Feed URL**: Release and Distribution builds set `SUFeedURL` to:
   ```text
   https://github.com/qier222/Kumu/releases/latest/download/appcast.xml
   ```
   Users can trigger a manual check from the Menu Bar, Main Window menu (`...`), or **Preferences → About**, and toggle background checks under **Preferences → General → Automatically check for updates**.
2. **Tag-Triggered Auto-Release (`.github/workflows/release.yml`)**:
   - Pushing a version tag matching `v*` (for example `v1.2.0` or `v1.2.0-beta.1`) or running **Actions → Release → Run workflow** builds `Kumu.app` on `macos-26`.
   - Sets `MARKETING_VERSION` from the tag (stripping the leading `v`) and `CURRENT_PROJECT_VERSION` from `Configs/Version.xcconfig` (falling back to `git rev-list --count HEAD` if empty).
   - If Apple Developer ID signing and notarization secrets are configured, signs with Developer ID (`Distribution` configuration), notarizes via `notarytool`, and staples `Kumu.app`. Otherwise, falls back to ad-hoc signing with a clear notice so releases still work out of the box.
   - Packages `Kumu-<version>.zip` + `Kumu-<version>.zip.sha256`.
   - If `SPARKLE_PRIVATE_KEY` is configured, runs Sparkle's `generate_appcast` with `--download-url-prefix https://github.com/qier222/Kumu/releases/download/<tag>/` to produce a signed `appcast.xml`.
   - Publishes the GitHub Release with auto-generated release notes and attaches all assets (`Kumu-<version>.zip`, `Kumu-<version>.zip.sha256`, and `appcast.xml`).

---

## One-Time GitHub Secrets Setup

Go to **GitHub Repository → Settings → Secrets and variables → Actions → New repository secret**.

### 1. Required for Signed Sparkle Auto-Updates

Generate an Ed25519 key pair using Sparkle's `generate_keys` tool (included in Sparkle releases):

```bash
/path/to/Sparkle/bin/generate_keys --account 0xtangerine-kumu
# Export the private key for GitHub Actions:
/path/to/Sparkle/bin/generate_keys --account 0xtangerine-kumu -x /tmp/sparkle_private_key.txt
```

Add these two repository secrets (delete `/tmp/sparkle_private_key.txt` afterward; never commit private keys):

| Secret | Description |
| --- | --- |
| `SPARKLE_PUBLIC_ED_KEY` | Base64 Ed25519 public key embedded into `Info.plist` (`SUPublicEDKey`) at build time. |
| `SPARKLE_PRIVATE_KEY` | Base64 Ed25519 private key passed to `generate_appcast --ed-key-file -` to sign `appcast.xml`. |

### 2. Optional: Apple Developer ID Code Signing

Required for Gatekeeper-trusted public macOS distribution (skipped with ad-hoc fallback if omitted):

| Secret | Description |
| --- | --- |
| `APPLE_CERTIFICATE_BASE64` | Base64-encoded `.p12` export of your **Developer ID Application** certificate (`base64 -i cert.p12 \| pbcopy`). |
| `APPLE_CERTIFICATE_PASSWORD` | Password used when exporting the `.p12` file. |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID. |

### 3. Optional: Apple Notarization

Requires Developer ID signing above. Provide **either** App Store Connect API Key secrets (recommended) **or** Apple ID secrets:

**Option A — App Store Connect API Key (recommended):**

| Secret | Description |
| --- | --- |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Base64-encoded `.p8` private key file. |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API Key ID. |
| `APP_STORE_CONNECT_API_KEY_ISSUER_ID` | App Store Connect Issuer UUID. |

**Option B — Apple ID + App-Specific Password:**

| Secret | Description |
| --- | --- |
| `NOTARIZATION_APPLE_ID` | Apple ID email address. |
| `NOTARIZATION_APP_PASSWORD` | App-specific password generated at `appleid.apple.com`. |

---

## Publishing a New Release

1. Update `Configs/Version.xcconfig` (`MARKETING_VERSION` and increment `CURRENT_PROJECT_VERSION`, which CI reads as the build number for Sparkle updates).
2. Create and push a version tag:

   ```bash
   git tag v1.2.0
   git push origin v1.2.0
   ```

3. Monitor the **Release** workflow under GitHub Actions. When it finishes:
   - `https://github.com/qier222/Kumu/releases/tag/v1.2.0` has `Kumu-1.2.0.zip`, `Kumu-1.2.0.zip.sha256`, and `appcast.xml`.
   - `https://github.com/qier222/Kumu/releases/latest/download/appcast.xml` automatically serves the new appcast to Sparkle clients.

---

## Local Release / Testing

For local signed builds, copy `Configs/Sparkle.local.xcconfig.example` to `Configs/Sparkle.local.xcconfig` (gitignored) and set `SPARKLE_PUBLIC_ED_KEY`.

Run the local packaging script:

```bash
# Dry run locally without uploading (skips notarization for local testing):
KUMU_RELEASE_TARGET=local KUMU_SKIP_NOTARIZATION=1 mise run release:sparkle

# Publish directly to GitHub Releases from your machine (requires `gh auth login`):
mise run release:sparkle
```

Legacy Cloudflare R2 upload remains available via `KUMU_RELEASE_TARGET=r2`.
