# Hero vs Zombie — v2

Android-first 2D top-down survival action RPG. Godot 4.7.2 standard, GDScript, Compatibility renderer. Offline single-player. This initial playable implementation is not a production-tested release.

## Gameplay

- Landscape multitouch: drag within the lower-left area to move, hold Attack on the right for directional melee combat, and tap the four skill buttons.
- Desktop editor controls: WASD or arrows, Space, keys 1–4, Esc.
- Five sequential campaign stages, wave spawning, four standard enemy types, three bosses, randomized loot, health recovery, coin/gem rewards, permanent hero XP, four abilities and four active skills (10 ranks), and four unlockable/equippable skins.
- Skill duration, damage, cooldown and/or range scale by rank. Hero level and ability upgrades increase combat statistics. Skins are cosmetic. Earn coins and gems through gameplay; no real-money purchases or online services.
- Local progress is stored in `user://profile.json`.
- The included original SVG sprites are stylized vector art with runtime movement, combat effects and skill effects; they are not frame-by-frame animation sheets. Music, voice and sound effects are not yet included. Maps are procedural arena layouts rather than hand-painted environments.

## Android build

1. Import `project.godot` into Godot 4.7.2, standard edition.
2. Install matching export templates and configure Android SDK and JDK 17.
3. Export the `Android` preset. The unsigned release APK uses both ARMv7 and ARM64.
4. Alternatively, commit the full project to a GitHub repository and run **Android Release Unsigned** under Actions. Download the artifact when the workflow succeeds.

The source and workflow were prepared without a local Godot build. Runtime, Android device testing, and CI export have not been performed. The release APK is unsigned; sign it before installation or distribution. Verify frame pacing, touch handling, game balance, and persistence on target devices before release.
