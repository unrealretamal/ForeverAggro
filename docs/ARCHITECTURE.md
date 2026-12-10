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

## v1.2 contract

Load order: `Locales/*` → `ForeverAggro.lua` → `Profiles.lua` → `Diag.lua` → `Wizard.lua` → `Options.lua`.
Each file owns its own frames and events; files talk only through `ns`.

### New settings (in every profile)

| Path | Type | Default | Meaning |
|---|---|---|---|
| `lead` | bool | true | tank lead bar on nameplates |
| `loose` | bool | true | mark enemies attacking a non-tank group member |
| `meterShow` | `"always"`/`"combat"` | `"always"` | `combat`: the meter only shows in combat and fades out after it |
| `classIcons` | bool | true | class icons in meter rows |

### New core API (ForeverAggro.lua)

| Name | Description |
|---|---|
| `ns.RegisterSlash(words, fn)` | add `/aggro <word> <rest>` subcommands from another file; `fn(rest)` |
| `ns.IsFirstRun()` | true when no SavedVariables existed at ADDON_LOADED (a new install) |
| `ns.IsWizardDone()`, `ns.MarkWizardDone()` | wizard flag |
| `ns.DebugInfo()` | `{ plates, tank, inCombat, locale, testMode }` snapshot for diagnostics |

### Tank lead (core)
`UnitThreatPercentageOfLead("player", plate)` is what Blizzard's own numeric threat shows while you
tank: your threat as a % of the next player's (100 = level, 200 = double; 0 = nobody else). It may be
secret: display only.

### Loose enemies (core)
An enemy is loose when `<plate>target` is a group member who is not a tank. Tanks: the player while
tank mode/detection says so, units with `UnitGroupRolesAssigned == "TANK"`, or
`GetPartyAssignment("MAINTANK", unit)`. If no tank is known in the group, nothing is marked. Any secret
`UnitIsUnit`/role answer means "unknown": no mark.

### Profiles (Profiles.lua)

SavedVariables v3:

```lua
ForeverAggroDB = {
  dbVersion = 3,
  profiles = { Default = { ...settings... }, ["My tank"] = { ... } },
  chars = { ["Name-Realm"] = { profile = "Default", tank = nil, dps = nil } },
  wizardDone = true,
}
```

A v2 save (flat settings at the root) becomes `profiles.Default`. `ns.Get`/`ns.Set` read and write the
active profile.

| Name | Description |
|---|---|
| `ns.Profiles.Current()` | active profile name |
| `ns.Profiles.List()` | sorted names, `"Default"` first |
| `ns.Profiles.Use(name)` | switch this character; returns `true` or `nil, errKey` |
| `ns.Profiles.Create(name, copyActive)` | create (empty = defaults, or a copy of the active one) and switch to it |
| `ns.Profiles.Delete(name)` | delete; the active profile and role references fall back to Default |
| `ns.Profiles.Reset()` | active profile back to defaults |
| `ns.Profiles.GetRoleProfile(role)`, `SetRoleProfile(role, name or nil)` | `role` = `"tank"`/`"dps"`; switch automatically when the role changes |
| `ns.Profiles.Export()` | text of the active profile, `FAGGRO1;...` |
| `ns.Profiles.Import(text)` | new profile from text, switches to it; returns its name or `nil, errKey` |

Error keys are `ns.L` keys: `ERR_NAME_EMPTY`, `ERR_NAME_EXISTS`, `ERR_DEFAULT`, `ERR_NOT_FOUND`,
`ERR_BAD_STRING`, `ERR_CORRUPT`. Show them with `string.format(L.MSG_PROFILE_ERROR, L[err])`.
Import never executes the text: it is parsed field by field and every value goes through the settings
schema.

### Diagnostics (Diag.lua)
`/aggro diag` (`diagnostico`): client build, interface, locale, instance, combat, group, role, whether
`issecretvalue` exists, and for the target plus up to 5 enemy nameplates the type of each threat value
(`secret`/`none`/number). It never compares or prints a secret, only its type. The lines also go into a
copy popup.

### Wizard (Wizard.lua)
Shown once at login for new installs (`ns.IsFirstRun()` and not `ns.IsWizardDone()`), after combat if
needed. `/aggro setup` (`asistente`) reopens it. Steps: language → role → aggro sound (with Listen) →
done (Try it / Finish). Every choice goes through `ns.Set`.

### Options (Options.lua)
Adds `lead`, `loose`, `meterShow`, `classIcons`, and a Profiles section (active profile, new, copy,
reset, delete, role profiles, export and import popups).

### Test harness additions
`UnitThreatPercentageOfLead` (`h.setThreat(u, mob, status, scaled, tanking, lead, raw)`), per-unit
`UnitGroupRolesAssigned` (`W.units[u].role`), `GetPartyAssignment` (`W.units[u].mainTank`),
`UnitIsUnit` (same `W.units` table; `W.secretUnitIsUnit`), `EventRegistry` and `h.editMode(on)`,
`CLASS_ICON_TCOORDS`, `StaticPopupDialogs`/`StaticPopup_Show` with `h.popups`, `h.popupAccept(name, text)`
and `h.popupCancel(name)`, `GetBuildInfo`, `IsInInstance` (`W.instance`), `GetRealmName`/`UnitFullName`
(`W.realm`), Button `Click`, and EditBox methods. A spec can add missing widget methods locally with
`H.M.Method = H.M.Method or function() end`; do not edit tests/harness.lua from a feature branch.