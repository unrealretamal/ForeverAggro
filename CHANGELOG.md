# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Planned for `1.2.0`:

### Added
- Tank lead bar on nameplates: your threat as a % of the next player's (100% level, 200% safe), and the lead % replaces the 100% text while you hold the mob. Shown even when the game hides the exact value.
- Loose enemy mark: a warning icon on enemies attacking a group member who is not a tank (needs a known tank in the group; nothing is marked when the game keeps the target secret).
- Retail-style meter: "only in combat" mode with a fade-out, class icons, and Edit Mode support (drag it while Edit Mode is open).
- Profiles: one per character, automatic switching for tanking and damage/healing, new/copy/reset/delete, and export/import as text. Importing never runs code; every value is checked.
- First-run setup wizard (language, role, aggro sound, try it). `/aggro setup` reopens it.
- `/aggro diag` prints what the client exposes (readable or secret threat values) for bug reports, with a copy box.
- `/aggro profile NAME` switches profile.

### Changed
- Settings are stored per profile (SavedVariables v3). Existing settings move into the `Default` profile automatically.

Planned for `1.1.0`:

### Added
- Native Blizzard Settings options panel (`Options.lua`).
- Support for 11 client languages (`enUS`, `esES`, `esMX`, `deDE`, `frFR`, `itIT`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`) with automatic English fallback.
- Per-alert sound configuration (`aggro`, `warn`, `lost`, `slip`), audio channel selection (`Master`, `SFX`, `Dialog`), master sound switch, and a `"None"` option to mute individual alerts.
- Bundled `"uwu onii-chan"` alert sound (`Media/uwu.ogg`) and optional `LibSharedMedia-3.0` sound support.
- Nameplate bar layout settings: position (below or above health bar), horizontal/vertical offset, bar thickness, percentage placement (`LEFT`, `RIGHT`, `INSIDE`, or hidden), and percentage font size.
- Target threat meter scale and width settings.
- Option to show a grey `0%` bar on attackable enemies with no threat while in combat.
- Option to colour the nameplate threat bar along a green-to-red gradient by threat percentage.

### Fixed
- Throttled centre-screen alerts per message so an "about to pull" warning no longer swallows an immediate escalation to `YOU HAVE AGGRO!`.

## [1.0.0]

### Added
- Enemy nameplate threat bar, percentage text, coloured border, and pulsing warning animations.
- Draggable target threat meter for party, raid, and pets with configurable row cap (`/aggro rows N` / `/aggro filas N`) and position reset.
- Centre-screen threat alerts with Raid Warning sound for DPS (`YOU HAVE AGGRO!`, `Careful, about to pull aggro!`) and tanks (`AGGRO LOST!`, `Losing aggro!`).
- Automatic tank role detection (group `TANK` role, Warrior Defensive Stance, Druid Bear / Dire Bear Form, Paladin Righteous Fury) and manual override (`/aggro tank auto|on|off`).
- Secret-value safety (`issecretvalue`) for WoW Forever (`## Interface: 16001`): purple border on nameplates and unsorted meter rows instead of Lua errors.
- English and Spanish slash commands (`/aggro` and `/faggro`).
- Blizzard native threat CVar support (`threatShowNumeric` and `threatWarning`).
