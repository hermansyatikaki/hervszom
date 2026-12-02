# Hero vs Zombie — v6 visual remake

Godot 4.7.2 Stable, GDScript, GL Compatibility, Android landscape. Package `miku.hero.vs.zombie`. Release unsigned APK; ARMv7 and ARM64 in one APK. Source based on v5. No local build was performed.

## Changes

- Anime illustrated lobby, player portrait, updated launcher icon, dark violet/red interface, hero loadout, ability/skill upgrades, and stage cards.
- Five arena textures, illustrated sprites isolated from the approved visual concept, recolored skins, derived four-frame motion atlases, shadows, attack trails, frost, shield, lightning, damage numbers, and boss HP UI.
- Original synthesized looping lobby and combat music, 14 short sound effects, eight bounded SFX voices, and persistent audio controls.
- Existing progression, coins, gems, stages, combat rules, drop probabilities, and save compatibility retained. Audio settings are optional new keys in the profile.
- Full viewport stretch removes fixed-aspect letterboxing; wide screens may stretch the presentation.
- GitHub Actions runs headless import, startup smoke check, Android Release export, unsigned verification, and ABI checks. Artifacts are named `Hero-vs-Zombie-Release-Unsigned-v6`.

## Limits

The original reference is a cinematic concept, not a running game. This revision is not pixel-identical to that reference. Character animations are derived from isolated still poses, not hand-drawn multi-directional combat animation. Ravager and Architect share a recolored boss sprite. The arena illustrations combine procedural textures and scenery fragments, not a complete production tile set. The existing one-hero/four-skin system remains; multi-hero roster, inventory, shop and events from the reference are not implemented. The sound is synthesized, not a recorded orchestral soundtrack. The new revision has not been executed or exported on GitHub yet; device behavior and frame rate are unverified.

## Build

Push the entire source directory to the repository's main branch and open Actions > Android Release Unsigned. Download the uploaded artifact after success, then sign the APK before installation. No keystore is included.
