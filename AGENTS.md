# AGENTS.md

This branch, `dev-tools`, is `main` plus `Tests`, `docs/testing.md` and this file. Change everything else on `main`, then
`git switch dev-tools && git merge main`. Never merge it into `main`.

Puts audio waves into SpringBoard (home screen, lock screen, media player, Control Center), Music and Spotify.
[AudioSnapshotServer2](https://github.com/ryannair05/AudioSnapshotServer2) captures the audio and
[libmitsuha6](https://github.com/ryannair05/libmitsuha6) draws; this repo decides where the views go and when they run.

Build: `make package` (Theos, rootless), after the other two. `Tests/run-simulator.sh` runs the SpringBoard part in a
Simulator.

| Read | Before |
|------|--------|
| `docs/ios-compatibility.md` | touching a hook, or supporting a new iOS |
| `docs/testing.md` | testing, or finding out why there are no waves |

## Contracts

- iOS 15 and later. Keep the old path working when adding a new one, and say which iOS a change was run on.
- Pick classes at runtime instead of comparing versions, with one check at most: see the rules in
  `docs/ios-compatibility.md`.
- Playback and visibility policy belongs in `PlaybackCoordinator.m`. Hooks only report whether their surface is visible.
- Keep the display state fallback there: without it nothing shows in the emulator.
- Comments on renames give the old name, the new name and the version, nothing more.
- Declare private classes and methods with Apple's availability macros: `Springboard/PrivateAPI.h`.

## Logos

- `%orig;` passes the original arguments even after you reassign them. To change one: `%orig(arg1, changed)`.
- `MSHookIvar` only works inside `%hook`. Elsewhere use `class_getInstanceVariable` and `object_getIvar`.
- Don't write `frame`, `bounds`, margins, stack spacing or other layout inputs from a `layoutSubviews` hook: it can loop
  during rotation. Prepare once from an entry point outside layout.
