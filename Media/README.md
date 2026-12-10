# Media Assets

## Adding custom alert sounds

All bundled alert audio files belong in `Media/` (already marked binary in `.gitattributes`) and must follow these specifications:

- **Format**: Ogg Vorbis (`.ogg`)
- **Channels**: Mono
- **Sample rate**: 44.1 kHz
- **Duration**: Short alert cue (roughly 0.5–2 seconds, trimmed of leading/trailing silence)
- **Loudness**: Normalised to approximately **-14 LUFS** without clipping
- **File naming**: Lowercase ASCII without spaces (`<key>.ogg`, e.g., `uwu.ogg`), referenced in-game as `Interface\AddOns\ForeverAggro\Media\<key>.ogg`

## The `uwu.ogg` slot

`Media/uwu.ogg` is the reserved file path for the `"uwu onii-chan"` alert sound (`uwu` key in `ns.SoundOptions()`). If the file is missing or `PlaySoundFile` returns `nil`, ForeverAggro falls back automatically to the built-in Raid Warning sound (`SOUNDKIT.RAID_WARNING`).

## Licence requirement

Every audio file committed to `Media/` must be **CC0 / Public Domain** or under a permissive licence that allows commercial-platform distribution (such as CurseForge Authors Rewards and Wago revenue share) and MIT-compatible redistribution. Document the exact source and licence in [`CREDITS.md`](../CREDITS.md) before cutting a release.

## Content rating rule

All bundled sounds must comply with World of Warcraft's **ESRB T (Teen)** / **PEGI 12** content rating: no profanity, hate speech, explicit material, or unlicenced third-party voice/music clips.
