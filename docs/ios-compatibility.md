# iOS compatibility

What changed in iOS under this tweak, how the code copes, and how sure we are. Add a row when you find the next one.

**Ran on:**

- iOS 15.1 on an iPhone XS: everything, with Spotify 9.0.48.
- iOS 27.2.1 in an emulator: everything except Spotify's player. Music had a cover from a test tweak, as it couldn't play.
  Spotify 9.2.10 starts there with every hook in place, but without a login its player was only read in the binary.
- iOS 18.5 (iPhone and iPad) and 26.4 (iPhone) in the Simulator's own SpringBoard, with a made-up signal: Home Screen, lock
  screen and Notification Center. On 18.5 also the lock screen's player and Control Center's module, put on the Home Screen
  by a test.
- iOS 16 and 17 were only read in their firmware. Nobody has run them.

## Class changes

The declarations in `Springboard/PrivateAPI.h` and the `Tweak.h` of Music and Spotify carry these versions as
`API_AVAILABLE`, `API_DEPRECATED_WITH_REPLACEMENT` and `API_OBSOLETED_WITH_REPLACEMENT`.

| What | Before | After | Boundary: last seen → first seen | Handled in |
|------|--------|-------|----------------------------------|------------|
| Home screen | `SBIconController` is a `UIViewController` | it is an `NSObject`; `SBHomeScreenViewController` (there since 15.0) owns the icons | 16.5 → 17.0 | `HomescreenTweak.xm` constructor |
| Icons hidden | no such method | `SBHomeScreenViewController.iconContentHidden`, which even its initializer sets with the setter | 16.5 → 17.0.3 | the setter in `HomescreenTweak.xm`; `frontDisplayDidChange:` covers the rest |
| Is the lock screen up | `+[SBCoverSheetPresentationManager sharedInstanceIfExists]` | one manager for each window scene | 26.5 → 27.2.1 | `SBLockScreenManager.isLockScreenVisible`, on all versions |
| Control Center's media tile | `MRUControlCenterViewController` | `MRUMediaControlsModuleViewController` | both in 18.0 and 18.1; the old one is gone in 18.3 | `ControlCenterTweak.xm` |
| The same, in Swift | | `MRUNewMediaControlsModuleViewController`, under the old name from 26.0 | only in 18.4 and 18.5 | the same |
| Lock screen player | `MRUCoverSheetViewController` in SpringBoard | a Live Activity drawn by the `MediaRemoteUI` process | in use on 27.2.1. SpringBoard can show it from 17.0 on (`-[CSActivityManager _itemIsNowPlaying:]`), and the old class is still in 27.3 | both, `SBTweak.xm` |
| Row that hosts it | `CSActivityItemViewController` (from 16.0, `activityHostViewController`) | `CSActivityListItemViewController` (`hostViewController`, inherited) | 18.5 → 26.0 | the same |
| Lock screen footer | rearmost view | above the notification list, so above the player; on 18.5 only the first time | 18.2 → 18.5 | `viewIsAppearing:` in `ios13SBLS` |
| Music artwork view | `MusicApplication.ArtworkComponentImageView` | `MusicArtworkComponentImageView` | 16.0 | `MusicTweak.xm` constructor |
| The same | `MusicArtworkComponentImageView` | Swift views, so what Music tells `MPNowPlayingInfoCenterArtworkContext` | 17.6.1 → 18.0 | the same |
| Spotify's videos | `-[SPTVideoDisplayView refreshVideoRect]` | `refreshVideoRect:` | before Spotify 9.0.48; 9.2.10 is the same | `SpotifyTweak.xm`, which hooks both |
| Music's code | `MusicApplication.framework` in the app, so `MusicApplication.NowPlayingContentView` | in the app's binary, so `Music.NowPlayingContentView` | 17.6.1 → 18.0 | only the first is needed: it is for the artwork view |

These don't change between 15.0 and 27.3: `-[SpringBoard frontDisplayDidChange:]`, the three `SBCoverSheet…Notification`s,
`_willPresent`, `_didPresent`, `_willDismiss` and `_didDismiss` of `SBControlCenterController`,
`CSFixedFooterViewController`, `kMRMediaRemoteNowPlayingInfoDidChangeNotification`,
`MusicNowPlayingControlsViewController` and its four methods, `MRMediaRemoteGetNowPlayingInfoWithOptionalArtwork`, `kMRMediaRemoteNowPlayingInfoArtworkIdentifier`,
`-[MPNowPlayingInfoCenterArtworkContext setArtworkData:]`, `+[SBSRelaunchAction actionWithReason:options:targetURL:]`,
`-[FBSSystemService sendActions:withResult:]` and `+[UIImage _applicationIconImageForBundleIdentifier:format:scale:]`.

**How we know.** The methods were looked up in the running system on 15.1 and 27.2.1, in the simulators of 18.5, 26.4 and 27.3,
and in the firmware of 16.5, 17.0 and 18.1; Music also in 17.6.1, 18.0 and 26.0. Other boundaries come from header dumps, SDK
stubs and firmware diffs. A class in an SDK stub is no proof that iOS uses it, and one missing from a dump no proof that it is
gone.

**Still open:**

- Which version was the last to use `MRUCoverSheetViewController`.
- In which version of Spotify `NowPlaying_ViewImpl.NowPlayingViewController` replaced `SPTNowPlayingViewController`. 9.0.48 and
  9.2.10 have the new one.

Where audio is captured on each version is in
[AudioSnapshotServer2](https://github.com/ryannair05/AudioSnapshotServer2/blob/master/docs/audio-capture.md).

## Rules that follow

- **Look the class up; don't compare versions.** Only one side exists, or it has the wrong superclass, so
  `objc_getClass` and `isSubclassOfClass:` need no boundary. Where both sides exist, hook both: iOS makes only one.
- **One check, not two.** Where one path serves two classes, ask `respondsToSelector:` which it is, and silence the compiler's
  request for `@available` there: our boundaries are only the versions somebody looked at. Where only one class can arrive, ask
  nothing. Read in Apple's code what does, on iPad too, before removing a check.
- **Declare private API with its versions,** and an object with the class that Apple's own declaration gives it.
- **Hooking a class chosen at runtime:** `%hook Placeholder` in a `%group`, then `%init(Group, Placeholder = cls)`.
  Logos then types `self` as `id`: write `[self view]`, because `self.view` does not compile.
- **Decide layering by the actual order of subviews,** not by version.
- **Recognise the media player** by its descriptor's `platterTargetBundleIdentifier`, `com.apple.MediaRemoteUI`. Every
  other Live Activity uses the same row class and must be left alone.
- The player's contents are another process's layers. SpringBoard can put views behind them but cannot see inside, so
  artwork colors come from `MRMediaRemoteGetNowPlayingInfo`, not from a view.
- One renderer is shared by successive rows. A row that disappears may only stop it while it is still its superview.

## What covers the home screen

Another app, the app switcher and the lock screen stop its waves (`HomeScreenOcclusion` and the cover sheet
notifications). Control Center and Spotlight only blur it, so there the waves are paused: they hold their shape, because
every new frame would have the blur drawn again. Control Center tells `SBControlCenterController`. Spotlight posted
nothing on 27.2.1, but its keyboard does, and that is what lies over the waves.

## Control Center

The waves go into the view that clips the player to the tile's rounded corners, behind its controls. The small tile and
the expanded player are the same view. `MSHFTileWavesView` scales the waves with it instead of resizing them.

| iOS | Module | That view |
|-----|--------|-----------|
| 15-18.1 | `MRUControlCenterViewController` | `contentView` of its `MRUControlCenterView` |
| 18.0-18.5 | `MRUMediaControlsModuleViewController` | `containerView` of its `MRUMediaControlsModuleView` |
| 18.4 and later | the Swift one | the first `MediaControls.MediaControlsModuleSessionView`, above its `…BackgroundView` |

- Seen on 15.1 and 27.2.1. The Simulator has no Control Center: there, 18.5's module was shown on the Home Screen, and
  26.4's in a test app.
- They start in `viewWillAppear:`. Control Center takes 1.4 seconds to appear, and iOS 15.1 calls `viewIsAppearing:` only
  at the end of that. The lock screen's player has the same problem.
- The Swift module often makes its tiles only after it appeared, so the tile's `didMoveToWindow` puts the waves in.
- From iOS 18, Control Center has a page with a second, larger player. Both exist at once, so each gets its own config
  and view.

## The display state fallback

`PlaybackCoordinator.m` starts audio only while the display is on, from `com.apple.iokit.hid.displayStatus`. In the
emulator nothing publishes it: it stays 0 with the screen on, and waves never start. Until it has been nonzero once,
`com.apple.springboard.hasBlankedScreen` decides instead. iOS 27's own daemons still use `displayStatus`, so phones
should never need the fallback, but that is an inference. Keep the fallback: without it the emulator shows nothing.

A blanked screen always counts as off. On 27.3, SpringBoard posts it whenever the backlight isn't active, which
includes an Always-On display (read in `SBDisplayHasBlankedNotificationPolicy`, not run).

## Artwork

MediaRemote announces new information for every seek and pause, without the artwork. The coordinator only looks when a surface is
visible, and first asks `MRMediaRemoteGetNowPlayingInfoWithOptionalArtwork` for the information without the image. If
`ArtworkIdentifier` is unchanged, it leaves it at that.

Only the average color is kept. `MSHFAverageColorOfImageData` in libmitsuha6 has ImageIO decode the image at 40 pixels and
adds them up, which is at most 2 of 255 off the true average.

On iOS 15-17, Music hands its artwork view a `UIImage`. All covers seen on 15.1 have a `CGImage`. An image made from an
`IOSurface` has none, and iOS makes no thumbnail of it either: it would have to be drawn.

## Settings

PreferenceLoader adds rows by hooking `PSUIPrefsListController` and `PrefsListController`. Settings became SwiftUI, and
both classes are gone, so on newer iOS no tweak's settings show up. The bundle itself still works there.

| iOS | First page | Shows rows |
|-----|-----------|------------|
| 15-17 | `PSUIPrefsListController` | PreferenceLoader 2.2.6 (Procursus) |
| 18-26 | `SettingsApp.PrimarySettingsListModel` | a fork, [Yves000/preferenceloader](https://github.com/Yves000/preferenceloader) 2.3.3, by its source; not run |
| 27 | `SettingsApp.SettingsSidebarListState` | neither of them |

The pages are Objective-C and UIKit. **Ran on:** 15.1 on the iPhone, 27.2.1 in the emulator, and in a test app on the 18.5
simulator (iPhone and iPad). A respring goes through `SBSRelaunchAction`, which SpringBoard takes from any process that has
`com.apple.frontboard.shutdown`. Settings has it on every version checked, from 15.1 to 27.2.1.

Sandboxed apps can't see the preference domain, so Settings writes them a copy below the jailbreak's root. That root is a
constant of the package (`THEOS_PACKAGE_INSTALL_PREFIX`). Don't use `ROOT_PATH_NS` for it: in Carryseed it returns the path
without the root, and then no app sees a setting.

## Checking a new iOS version

1. Class shapes: `dyld_info -objc FRAMEWORK` on a simulator runtime's frameworks (`xcrun simctl list runtimes -j` has the
   paths). Music is not in simulators; its binary must come from firmware.
2. Versions you don't have: `ipsw extract --remote --files --ranged --pattern '/Music\.app/Music$' URL` fetches single files
   out of a firmware image, a few dozen megabytes each (`ipsw download ipsw --device D --version V --urls` has the URL). For the
   frameworks, `--dyld --dyld-arch arm64e` fetches the shared cache, about 3 GB. Then `ipsw class-dump CACHE FRAMEWORK --class`
   with the framework's full path. [ipsw-diffs](https://github.com/blacktop/ipsw-diffs) for what changed between two builds,
   including entitlements, and GitHub code search for `<ClassName>.h` in header dumps.
3. At runtime, with a throwaway tweak: log `class_getInstanceMethod` for every hooked selector. A class that still
   exists can have lost the method, and hooks on it then fail silently.
4. Then walk the chain in [testing.md](https://github.com/ryannair05/MitsuhaSix/blob/dev-tools/docs/testing.md).
