# Sparkle + Cloudflare R2 Release (Legacy)

> [!NOTE]
> Kumu now uses **GitHub Releases** and **GitHub Actions** as its default Sparkle update distribution channel. See [`docs/github-release.md`](./github-release.md) for the current workflow. To use the legacy Cloudflare R2 upload mode in `scripts/packageSparkleRelease.sh`, set `KUMU_RELEASE_TARGET=r2`.

Kumu uses Sparkle for direct macOS updates. Release archives, delta updates, release notes, and `appcast.xml` can optionally be uploaded to Cloudflare R2.

## One-time Setup

1. Create the public R2 bucket `kumu-updates` and attach a custom domain, for example `https://updates.example.com`.
2. Generate a Sparkle signing key:

   ```bash
   /path/to/Sparkle/bin/generate_keys --account 0xtangerine-kumu
   ```

3. Copy `Configs/Sparkle.local.xcconfig.example` to `Configs/Sparkle.local.xcconfig` and paste the printed public key:

   ```xcconfig
   SPARKLE_FEED_URL = https:/$()/updates.example.com/appcast.xml
   SPARKLE_PUBLIC_ED_KEY = ...
   ```

4. Keep the private key in Keychain, or export it into your CI secret store. Do not commit private keys. The local export path used during setup is `dist/sparkle/keys/0xtangerine-kumu-ed25519-private-key.txt`.
5. Configure Apple notarization credentials. The release script can use either `asc` auth or `notarytool` credentials:

   ```bash
   asc auth status
   ```

   Or store a `notarytool` profile in Keychain:

   ```bash
   xcrun notarytool store-credentials kumu-notarytool \
     --key /path/to/AuthKey_XXXX.p8 \
     --key-id XXXX \
     --issuer <issuer-uuid>
   ```

## Publish

Run:

```bash
mise run release:sparkle
```

Optional environment variables:

- `KUMU_R2_PREFIX`: upload objects under a prefix in the bucket.
- `KUMU_RELEASE_NOTES_FILE`: `.html`, `.md`, or `.txt` release notes copied next to the archive before appcast generation.
- `SPARKLE_BIN_DIR`: use an existing Sparkle distribution instead of auto-downloading tools into `dist/sparkle/tools`.
- `SPARKLE_ED_KEY_FILE`: private EdDSA key file for CI.
- `SPARKLE_PRIVATE_KEY`: private EdDSA key passed through stdin to `generate_appcast`.
- `KUMU_SPARKLE_DOWNLOAD_URL_PREFIX`: override archive URLs in the appcast.
- `KUMU_NOTARIZATION_METHOD`: `auto` (default), `asc`, or `notarytool`.
- `KUMU_NOTARYTOOL_PROFILE`: `notarytool` Keychain profile. Defaults to `kumu-notarytool` when a matching profile exists.
- `KUMU_NOTARY_KEY_PATH`, `KUMU_NOTARY_KEY_ID`, `KUMU_NOTARY_ISSUER_ID`: App Store Connect API key values for `notarytool`. The script also accepts `ASC_PRIVATE_KEY_PATH`, `ASC_KEY_ID`, and `ASC_ISSUER_ID`.
- `KUMU_NOTARIZATION_TIMEOUT`: notarization wait timeout. Default is `30m`.
- `KUMU_SKIP_NOTARIZATION=1`: skip Apple notarization for local dry runs only. Do not use for public downloads.

The script builds the `Distribution` configuration, verifies Developer ID signing, notarizes and staples `Kumu.app`, packages it with `ditto`, runs `generate_appcast`, then uploads all current files in `dist/sparkle/updates` except `old_updates/`.

For direct downloads, the script also uploads a stable alias:

```text
https://updates.example.com/Kumu-latest.zip
```

`Kumu-latest.zip` is copied outside `dist/sparkle/updates` before upload so Sparkle does not treat the alias as a separate appcast update item.
