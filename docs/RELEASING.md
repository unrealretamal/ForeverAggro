# Releasing ForeverAggro

## Release checklist

1. Run the unit test suite (`lua5.1 tests/run.lua`) and verify all tests pass.
2. Check Lua 5.1 syntax (`luac5.1 -p`) on every `.lua` file and review `luacheck .` output.
3. Verify that every bundled media file (including `Media/uwu.ogg`) has a confirmed CC0 or commercial-use-compatible licence recorded in [`CREDITS.md`](../CREDITS.md).
4. Update [`CHANGELOG.md`](../CHANGELOG.md): move items from `## [Unreleased]` into `## [X.Y.Z]` with the release date.
5. Check `## Version:` in `ForeverAggro.toc`:
   - Currently set to `## Version: @project-version@`, which `BigWigsMods/packager` automatically replaces with the git tag at build time.
   - Only set a literal version string in `ForeverAggro.toc` if producing a release archive manually outside the packager.
6. Commit the release preparation changes, create an annotated tag (`git tag -a vX.Y.Z -m "vX.Y.Z"`), and push the tag (`git push origin vX.Y.Z`) to trigger [`.github/workflows/release.yml`](../.github/workflows/release.yml).

## Repository secrets

Configure these secrets in GitHub under **Settings → Secrets and variables → Actions**:

| Secret | Platform | Notes |
|---|---|---|
| `CF_API_KEY` | CurseForge | API token used to upload releases and resolve CurseForge game versions. |
| `WAGO_API_TOKEN` | Wago Addons | API token from your Wago Addons dashboard. |
| `WOWI_API_TOKEN` | WoWInterface | API token from WoWInterface File Control Panel. |
| `GITHUB_TOKEN` | GitHub Releases | Provided automatically by GitHub Actions (passed as `GITHUB_OAUTH`; `release.yml` grants `permissions: contents: write`). |

`BigWigsMods/packager` skips any platform whose token or TOC project ID is unset, so platforms can be enabled incrementally.

## Project IDs in `ForeverAggro.toc`

Once the project pages exist on CurseForge, Wago Addons, and WoWInterface, add their IDs to `ForeverAggro.toc`:

```toc
## X-Curse-Project-ID: <id>
## X-Wago-ID: <id>
## X-WoWI-ID: <id>
```

## Packager & WoW Forever (`16001` / `camelot`) findings

Investigated against `BigWigsMods/packager@v2` (floating `v2` tag currently points to `v2.7.0`, with Forever support added in `v2.6.0` / PR `#202`):

- **Automatic detection from TOC**: `release.sh` maps interface `16???` (`toc_to_type`) to `game_type="forever"` and converts `16001` to game version `1.60.1`. Because Forever is the only interface in `ForeverAggro.toc`, `release.sh` detects `game_type="forever"` automatically without needing `-g`.
- **Flags**: No `-g` flag is passed in `release.yml` (the packager README recommends letting the TOC drive detection). If a manual override is ever required, `release.sh` accepts `-g forever`, `-g camelot`, or `-g 1.60.1`.
- **Multi-TOC suffixes**: `release.sh` recognises `-Camelot.toc` / `_Camelot.toc` (and generates `_Camelot.toc` when splitting via `-S` / `enable-toc-creation: yes`). ForeverAggro targets Forever only, so a single `ForeverAggro.toc` with `## Interface: 16001` and `## AllowLoadGameType: camelot` is sufficient.
- **Package filename**: For a single non-retail flavor, `release.sh` appends `-forever` to the package version/zip name unless the git tag already ends with `-forever`.
- **Platform mapping**:
  - **Wago Addons**: Confirmed live via `https://addons.wago.io/api/data/game`, which lists `"forever": ["1.60.1"]` under `patches`. `release.sh` sends `"supported_forever_patches": ["1.60.1"]`.
  - **WoWInterface**: Confirmed live via `https://api.wowinterface.com/addons/compatible.json`, which lists `{ "id": "1.60.1", "name": "WoW Forever", "game": "Forever", "interface": "16001" }`. `release.sh` maps `forever` to `"Forever"`.
  - **CurseForge**: `release.sh` maps `forever` to `gameVersionTypeID = 88568` and queries `$project_site/api/game/wow/versions` with `CF_API_KEY`.
  - **GitHub Releases**: `release.sh` writes `{ "flavor": "forever", "interface": 16001 }` in `release.json`.

### Explicit uncertainties to check on first release

- **CurseForge live version list**: `/api/game/wow/versions` requires an authenticated `CF_API_KEY` (`x-api-token`), so it could not be queried unauthenticated in advance to confirm `"1.60.1"` is active under `gameVersionTypeID 88568`. On the first tagged upload, inspect the GitHub Actions log to confirm CurseForge accepts `1.60.1` without a `"No CurseForge game version match"` warning.
- **Floating action tag**: `BigWigsMods/packager@v2` tracks the latest `v2.x` release (`v2.7.0` at time of writing). Pin to a specific release tag or commit SHA if reproducible builds are preferred.

### Sources

- https://github.com/BigWigsMods/packager
- https://github.com/BigWigsMods/packager/releases/tag/v2.6.0
- https://github.com/BigWigsMods/packager/pull/202
- https://github.com/BigWigsMods/packager/releases/tag/v2.7.0
- https://github.com/BigWigsMods/packager/blob/v2/README.md
- https://github.com/BigWigsMods/packager/blob/v2/release.sh
- https://addons.wago.io/api/data/game
- https://api.wowinterface.com/addons/compatible.json

## Blizzard UI Add-On Development Policy & monetisation

ForeverAggro must strictly comply with Blizzard's UI Add-On Development Policy:

- **Allowed**:
  - CurseForge Authors Rewards program.
  - Wago Addons subscription revenue share.
  - Voluntary external donation links (e.g., Ko-fi, Patreon) placed **only** in external documentation (`README.md`, `README.es.md`, and portal descriptions such as `docs/CURSEFORGE.md`).
- **Not allowed**:
  - Soliciting donations **in-game** (chat messages, tooltips, options panel, popups, or frames).
  - In-game advertisements.
  - Paid, locked, or "premium" features.
  - Obfuscated or non-readable Lua code.
