# Credits

## Author

- **Diego Ramos Retamal** — design, implementation, and Spanish (`esES`) localisation.

## Testing

- Pure Lua 5.1 test runner (`tests/run.lua`) with an in-memory WoW API stub harness (`tests/harness.lua`, including opaque secret-value proxies) and shared fixtures/assertions (`tests/lib.lua`).

## Sounds & Assets

| Sound / Asset | Source | Licence | Notes |
|---|---|---|---|
| `Media/uwu.ogg` | TBD — must be CC0 or similar commercial-use licence before release | TBD | Bundled alert sound slot (`uwu` key, `"uwu onii-chan"`). |
| `SOUNDKIT.RAID_WARNING` (`8959`) | World of Warcraft client | Blizzard Entertainment (not redistributed) | Referenced by `SOUNDKIT` ID only. |
| `SOUNDKIT.READY_CHECK` (`8960`) | World of Warcraft client | Blizzard Entertainment (not redistributed) | Referenced by `SOUNDKIT` ID only. |
| `SOUNDKIT.ALARM_CLOCK_WARNING_3` (`12889`) | World of Warcraft client | Blizzard Entertainment (not redistributed) | Referenced by `SOUNDKIT` ID only. |
| `SOUNDKIT.UI_RAID_BOSS_WHISPER_WARNING` (`11274`) | World of Warcraft client | Blizzard Entertainment (not redistributed) | Referenced by `SOUNDKIT` ID only. |

## Optional Libraries

- **LibSharedMedia-3.0** — listed in `## OptionalDeps`; used only if already loaded by another addon (not bundled).
