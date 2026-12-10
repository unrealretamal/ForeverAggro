# ForeverAggro architecture

ForeverAggro is a WoW Forever addon (`## Interface: 16001`, modern client with Midnight's addon rules).
Threat values can arrive as **secret values**: pass them to widgets (`StatusBar:SetValue`,
`FontString:SetText`/`SetFormattedText`), never compare them, do arithmetic on them, concatenate them,
index with them or use them in a boolean test. Check `issecretvalue(v)` before branching on any value
that comes from a unit or threat API.

## Load order (ForeverAggro.toc)

1. `Locales/*.lua` – each file only registers `ns.locales.<code> = { KEY = "text", ... }`.
2. `ForeverAggro.lua` – the core. Builds everything below on `ns`.
3. `Options.lua` – the options panel. Uses only the public `ns` API.

Every file starts with `local ADDON, ns = ...`.

## Saved variables (`ForeverAggroDB`)

Missing keys are filled from `ns.DEFAULTS` on `ADDON_LOADED`, so v1.0 saves keep their values.

| Path | Type | Default | Meaning |
|---|---|---|---|
| `plates` | bool | true | threat widget on enemy nameplates |
| `meter` | bool | true | target meter window |
| `alert` | bool | true | on-screen text alerts |
| `sound` | bool | true | **master** switch for alert sounds |
| `solo` | bool | false | show even when solo without a pet |
| `numeric` | bool | true | Blizzard's `threatShowNumeric` CVar |
| `locked` | bool | true | meter cannot be dragged |
| `tank` | `"auto"`/`"on"`/`"off"` | `"auto"` | role detection |
| `maxRows` | int 1–25 | 6 | meter rows |
| `locale` | `"auto"` or a locale code | `"auto"` | language |
| `zeroInCombat` | bool | true | in combat, attackable enemies without threat show a grey 0% bar |
| `gradient` | bool | false | bar colour from green to red by threat % |
| `border` | bool | true | coloured border around the plate's health bar |
| `plate.position` | `"BELOW"`/`"ABOVE"` | `"BELOW"` | threat bar under or over the health bar |
| `plate.x`, `plate.y` | number −50..50 | 0 | offset of the threat bar |
| `plate.height` | number 2..12 | 5 | threat bar thickness |
| `plate.text` | `"LEFT"`/`"RIGHT"`/`"INSIDE"`/`"NONE"` | `"LEFT"` | where the % goes |
| `plate.textSize` | number 7..18 | 10 | % font size |
| `meterScale` | number 0.5..2 | 1 | meter scale |
| `meterWidth` | number 140..400 | 220 | meter width |
| `meterPoint` | `{point, relPoint, x, y}` or nil | nil | saved meter position |
| `soundChannel` | `"Master"`/`"SFX"`/`"Dialog"` | `"Master"` | channel for alert sounds |
| `sounds.aggro` / `.warn` / `.lost` / `.slip` | sound key | `"raidwarning"` | sound per alert, `"none"` mutes that alert only |

Alerts: `aggro` = "YOU HAVE AGGRO!" (DPS), `warn` = about to pull (DPS), `lost` = tank lost the mob,
`slip` = tank about to lose the mob.

## Public `ns` API (core → options panel, tests)

| Name | Description |
|---|---|
| `ns.VERSION` | version string |
| `ns.DEFAULTS` | default settings (table above) |
| `ns.L` | localized strings; unknown keys fall back to English, then to the key itself |
| `ns.locales` | `code → strings` registered by `Locales/*.lua` |
| `ns.LOCALES` | ordered list `{ code = "enUS", name = "English" }` of the 11 client locales, native names |
| `ns.Get(path)` | read a setting, `path` like `"plate.height"` |
| `ns.Set(path, value)` | write a setting, clamp/validate it, apply it immediately (`ns.Apply()`) |
| `ns.Apply()` | re-layout plates and meter, re-apply CVars and language, refresh |
| `ns.SoundOptions()` | ordered list `{ key, label }` of selectable sounds: `none`, built-in, bundled files, LibSharedMedia sounds |
| `ns.PlayAlertSound(alert)` | play the sound of `aggro`/`warn`/`lost`/`slip`; respects the master switch and `"none"` |
| `ns.PreviewSound(key)` | play a sound key now, **ignoring** the master switch (the "Listen" button) |
| `ns.ToggleTest()` | 15 s test mode with fake rows and an alert |
| `ns.ResetMeter()` | meter back to its default position |
| `ns.OpenOptions` | set by `Options.lua`; `/aggro options` calls it when present |

Sound keys: `none`, `raidwarning` (default), `readycheck`, `alarm`, `bosswhisper`, `uwu`
(`Media/uwu.ogg`), and `lsm:<name>` for LibSharedMedia sounds. A file sound that fails to play falls
back to `raidwarning`.

## Tests

`lua5.1 tests/run.lua` runs every `tests/spec_*.lua`. `tests/harness.lua` simulates the WoW API and
loads the addon files in `.toc` order with a shared `ns`. Secret values are proxies that raise on
comparison, arithmetic, concatenation and indexing. Each spec gets `H`, `test`, the assertions and the
fixtures from `tests/lib.lua` as globals. The harness defaults to the `esES` locale.
