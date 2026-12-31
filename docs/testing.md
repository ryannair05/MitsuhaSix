# Testing

What runs without a phone, each on its repository's `dev-tools` branch:

| | |
|-|-|
| `Tests/run-simulator.sh UDID` | the SpringBoard part in a Simulator's SpringBoard, with a made-up signal: iOS 18.5 and later, iPad too. `… UDID state` says where the waves are and whether they run |
| `Tests/run.sh` in libmitsuha6 | every style with broken and extreme settings, alone and in pairs |
| `make -C Tests test` in AudioSnapshotServer2 | capture from a real mixer unit in every channel layout, analysis, delivery |

Three packages have to agree:

```
AudioSnapshotServer2  captures audio, sends features over UDP 127.0.0.1:44333
libmitsuha6           receives them, draws (MSHFView, MSHFConfig)
MitsuhaSix            puts the views into SpringBoard, Music and Spotify, and decides when they run
```

Build and install in that order. Building libmitsuha6 also copies its headers and dylib into `$THEOS`, which MitsuhaSix
links. All three build the rootless package; `make package THEOS_PACKAGE_SCHEME=` builds the rootful one.

When the packages require each other's new version, install all three at once with `dpkg --auto-deconfigure -i` (apt and
Sileo do that themselves). Plain `dpkg -i` leaves them half installed. On iOS 15-17, AudioSnapshotServer2's `postinst`
restarts the audio daemon, which otherwise wouldn't load it: a respring isn't enough.

On a locked phone, `Tests/DeviceProbe` can seem to hang: the phone dozes. Without music it receives nothing.

After a SpringBoard crash, ElleKit loads no tweaks until `/var/mobile/.eksafemode` is gone, and that includes daemons: an audio
daemon started meanwhile has no server until it is restarted, too. The waves then count as running, but at alpha 0.

## No waves: check in this order

1. **Loaded?** The dylibs are mapped in SpringBoard, or in the app.
2. **Server running?** `Tests/DeviceProbe` in AudioSnapshotServer2 prints a feature. Its first frame can be silent: look at
   several before deciding that nothing is captured.
3. **View there?** Find the `MSHF…View` in the hierarchy. Not there: the hooked class or method is gone, see
   [ios-compatibility.md](ios-compatibility.md).
4. **`isMSHFRunning` is NO?** The coordinator holds it back. It needs a visible surface, an active display and
   `MRMediaRemoteGetNowPlayingApplicationIsPlaying`.
5. **Running, with alpha 0?** The features say silence.

A probe tweak that logs these every few seconds finds the broken step quickly. The renderers are Swift classes named
`libmitsuhaforever.MSHF…`, so match with `containsString:`. Don't read `waveColor` with KVC: it is a `CGColorRef`, and
doing so crashed SpringBoard.

## What to look at

- Home screen: waves behind the icons and the dock.
- Lock screen: behind the notification list and the player. Player card: inside its rounded corners.
- Artwork color: use a cover that is clearly red or clearly blue, which shows swapped channels at once.
- Control Center and Spotlight over the home screen: the waves hold still behind the blur and go on afterwards.
- Control Center's media tile: small, expanded, and on iOS 18 and later its page with the large player.
- Pause hides the waves and play brings them back. Screen off and on. Switching the playing app.
- The lock screen needs an app that plays. iOS ends the playback of a tone from a tweak in SpringBoard when it locks.
- Music and Spotify, with the player open. Send the app to the background and come back, with the player open and closed.
  Music needs no subscription for that: play in another app and open Music's player.
- Smoothness: 30 frames per second from `CARenderServerGetFrameCounter` while only the waves move.
- Settings: every style and color in the preview; a change on the lock screen without a respring; then respring.

On iOS 27 PreferenceLoader shows no row (see [ios-compatibility.md](ios-compatibility.md#settings)). To open the pages
there, load `MitsuhaSixPrefs.bundle` in Settings from a small tweak and push its `principalClass`, which is what Settings
itself does. Going by the class name hides a missing `Info.plist`, and that crashes Settings on iOS 15.

A small app is enough as a source: it loops a generated tone with `AVAudioPlayer`, has the `audio` background mode and
sets `MPNowPlayingInfoCenter` with artwork.

iOS 27 can be tested without a phone in [Carryseed](https://github.com/everettjf/carryseed), which runs the real firmware.
`/Applications/Carryseed.app/Contents/MacOS/carryseed help` lists what it can do.
It loads tweaks only into SpringBoard and apps, never into daemons. That is enough for iOS 18 and later, where
SpringBoard does the capturing.
