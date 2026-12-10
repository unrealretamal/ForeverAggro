# ForeverAggro

[Leer en español](README.es.md)

ForeverAggro is a free World of Warcraft addon for **WoW Forever** (`## Interface: 16001`, `## AllowLoadGameType: camelot`). It brings retail-style threat visibility to classic-era gameplay on the modern client: enemy nameplate threat bars and borders, a group target threat meter, and centre-screen aggro alerts.

## Features

- **Enemy nameplate threat**: Threat bar, percentage, and coloured border around each enemy's health bar, with pulsing warnings when you are about to pull or lose aggro.
- **Nameplate customisation (1.1.0+)**: Configure bar position (below or above the health bar), horizontal/vertical offset, bar thickness, percentage placement (`LEFT`, `RIGHT`, `INSIDE`, or hidden), percentage font size, 0% grey bars on unthreatened combat enemies, and green-to-red threat gradient colouring.
- **Automatic tank detection**: Detects tank role from group role assignment (`TANK`), Warrior Defensive Stance, Druid Bear / Dire Bear Form, or Paladin Righteous Fury, with a manual override (`/aggro tank auto|on|off`).
- **Target threat meter**: Displays threat for every party/raid member and pet on your current hostile target, with configurable row limit, scale, width, and drag-and-drop positioning.
- **Centre-screen alerts and sounds**: On-screen alerts when approaching or pulling aggro (DPS) or slipping/losing aggro (Tank). Configurable master sound switch, audio channel (`Master`/`SFX`/`Dialog`), per-alert sound selection (including `"None"` to mute individual alerts), built-in Blizzard sounds, optional `LibSharedMedia-3.0` sounds, and the bundled `"uwu onii-chan"` sound (`Media/uwu.ogg`).
- **Native options panel & slash commands**: Integrates with Blizzard's Settings API alongside `/aggro` and `/faggro` chat commands.
- **Tank lead (1.2.0+)**: A thin second bar with your threat as a % of the next player's, the way Blizzard's own numeric threat shows it while you tank.
- **Loose enemies (1.2.0+)**: A warning icon on enemies attacking a group member who is not a tank.
- **Retail-style meter (1.2.0+)**: Optional "only in combat" mode with fade-out, class icons, and Edit Mode support.
- **Profiles (1.2.0+)**: Per character, automatic for tanking and damage/healing, with text export and import.
- **Setup wizard and diagnostics (1.2.0+)**: A first-run wizard, and `/aggro diag` for bug reports.
- **11 client languages**: Automatic client locale detection with manual override and English fallback.
- **Secret-value safe**: Built for WoW Forever's Midnight addon rules so restricted threat values are still displayed instead of breaking the UI.

## Screenshots

Screenshots are stored under [`docs/screenshots/`](docs/screenshots/) (placeholders to be added before release):

- `docs/screenshots/nameplates.png` — Enemy nameplates showing threat bars, percentages, and coloured borders.
- `docs/screenshots/meter.png` — Target threat meter in a group fight.
- `docs/screenshots/alert.png` — Centre-screen aggro alert.
- `docs/screenshots/options.png` — Native Settings options panel.

## Installation

### Addon manager (recommended)

Once published, install and update **ForeverAggro** via:

- CurseForge (WoW Forever) — *link TBD*
- Wago Addons — *link TBD*
- WoWInterface — *link TBD*

### Manual installation

1. Download the latest release zip from GitHub Releases or an addon portal.
2. Extract the `ForeverAggro` folder into your WoW Forever `Interface/AddOns/` directory so that `Interface/AddOns/ForeverAggro/ForeverAggro.toc` exists.
3. Restart the game or type `/reload` in chat.

## Slash commands

Both `/aggro` and `/faggro` are accepted. Subcommands work in English and Spanish:

| English | Spanish | Effect |
|---|---|---|
| *(none)* / `help` | *(none)* / `ayuda` | Print current version, detected role, settings, and command list. |
| `options` / `config` | `opciones` | Open the options panel (also from the AddOns menu on the minimap). |
| `move` / `lock` / `unlock` | `mover` | Unlock or lock the target threat meter for dragging. |
| `tank auto\|on\|off` | `tanque auto\|on\|off` | Set tank role detection mode (`auto`, `on`, or `off`). |
| `plates` | `placas` | Toggle threat bars and borders on enemy nameplates. |
| `meter` | `medidor` | Toggle the target threat meter window. |
| `alert` | `aviso` | Toggle centre-screen text alerts. |
| `sound` | `sonido` | Toggle the master switch for alert sounds. Text alerts keep showing. |
| `solo` | `solo` | Toggle threat display when solo without a pet. |
| `native` / `numeric` | `nativo` | Toggle Blizzard's native target threat percentage (`threatShowNumeric`). |
| `zero` | `cero` | Toggle the grey 0% bar on enemies without threat while in combat. |
| `gradient` | `degradado` | Toggle the green-to-red bar colour by threat %. |
| `border` | `borde` | Toggle the coloured border around the health bar. |
| `rows N` | `filas N` | Set maximum rows shown on the target meter (`1`–`25`, default `6`). |
| `test` | `prueba` | Toggle 15-second test mode (fake meter rows and a forced alert). |
| `reset` | `reset` | Reset the target meter to its default position. |
| `diag` | `diag` / `diagnostico` | Print what the game exposes (readable or secret threat values) and open a copy box, for bug reports. |
| `setup` / `wizard` | `asistente` | Open the first-run setup wizard. |
| `profile [NAME]` | `perfil [NOMBRE]` | Show the profiles or switch to one. |

Bar position, offsets, thickness, % position and size, meter scale and width, language and the sound of each alert are set in the options panel.

## Colour legend

### DPS / Healer

| Status | Colour | Behaviour |
|---|---|---|
| `0` (Low threat) | Grey | No border; bar at current % (or grey `0%` in combat if enabled). |
| `1` (About to pull) | Yellow | **Pulsing** border and bar; softer warning alert. |
| `2` (Insecure aggro) | Orange | Steady border and bar; aggro alert. |
| `3` (Tanking / aggro) | Red | Steady border and bar; aggro alert. |

### Tank (inverted colours)

| Status | Colour | Behaviour |
|---|---|---|
| `3` (Securely tanking) | Green | Steady border and bar. |
| `2` (Insecure / slipping) | Yellow | **Pulsing** border and bar; losing-aggro alert. |
| `1` (High threat, not tanking) | Orange | **Pulsing** border and bar; lost-aggro alert. |
| `0` (Aggro lost) | Red | **Pulsing** border and bar; lost-aggro alert. |

### Secret values

| Status | Colour | Behaviour |
|---|---|---|
| Secret value | Purple | Steady purple border and bar; white percentage text; no Lua comparisons or alerts. |

## Secret values on WoW Forever

WoW Forever (`16001`) runs on the modern client with Midnight's addon restrictions. In certain situations, threat status and percentages arrive as **secret values** — opaque values that addons can pass to UI widgets (`StatusBar:SetValue`, `FontString:SetFormattedText`/`SetText`) but cannot compare, sort, concatenate, index, or use in arithmetic.

ForeverAggro checks `issecretvalue()` before inspecting any unit or threat value:

- On **nameplates**, secret threat renders with a purple border and bar while still forwarding the value to the bar and percentage text.
- On the **target meter**, if any entry contains a secret percentage or tanking flag, the rows are displayed in group iteration order without sorting.
- **Alerts** never fire from secret status values.

## Languages

ForeverAggro registers all 11 official client locales under `Locales/`:

- `enUS` — English (reference set)
- `esES` — Español (España)
- `esMX` — Español (México)
- `deDE` — Deutsch
- `frFR` — Français
- `itIT` — Italiano
- `ptBR` — Português (Brasil)
- `ruRU` — Русский
- `koKR` — 한국어
- `zhCN` — 简体中文
- `zhTW` — 繁體中文

Any missing key in a translation automatically falls back to `enUS`.

## Running tests

ForeverAggro includes a pure Lua 5.1 test suite with an in-memory WoW API harness (including secret-value proxies) under `tests/`:

```sh
lua5.1 tests/run.lua
```

To run a single spec file:

```sh
lua5.1 tests/run.lua spec_core
```

## Contributing translations

1. Open [`Locales/enUS.lua`](Locales/enUS.lua) and copy the keys into the corresponding `Locales/<code>.lua` file.
2. Keep every `%s` and `%d` format placeholder in the exact same order.
3. Save the file as UTF-8 without BOM and LF (`\n`) line endings.
4. Run `lua5.1 tests/run.lua` to verify no syntax or locale errors were introduced.

## Support

ForeverAggro is 100% free with no ads, paywalls, or in-game donation prompts. If you want to support development externally:

- Ko-fi: `https://ko-fi.com/PLACEHOLDER`
- Patreon: `https://www.patreon.com/PLACEHOLDER`

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 Diego Ramos Retamal.
