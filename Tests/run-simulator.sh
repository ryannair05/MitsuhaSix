#!/bin/bash
# Runs the SpringBoard part in a Simulator's own SpringBoard. Needs simject in /opt/simject
# and libmitsuha6 next to this repository.
#
#   Tests/run-simulator.sh UDID              build, load it into that Simulator, respring
#   Tests/run-simulator.sh UDID COMMAND      state, play, pause, cover, uncover, lock,
#                                            wake, module, player
#   Tests/run-simulator.sh UDID remove       take it out again
set -euo pipefail

repository=$(cd "$(dirname "$0")/.." && pwd)
library=$repository/../libmitsuha6
installed=/opt/simject/MitsuhaSimulator
udid=${1:?which Simulator? xcrun simctl list devices}
command=${2:-build}

respring() {
    xcrun simctl spawn "$udid" launchctl stop com.apple.SpringBoard
}

case $command in
remove)
    rm -f "$installed.dylib" "$installed.plist"
    xcrun simctl spawn "$udid" launchctl unsetenv DYLD_INSERT_LIBRARIES
    respring
    exit
    ;;
state)
    start=$(date '+%Y-%m-%d %H:%M:%S')
    xcrun simctl spawn "$udid" notifyutil -p mitsuha.state
    sleep 1
    xcrun simctl spawn "$udid" log show --start "$start" --style compact \
        --predicate 'eventMessage BEGINSWITH "[MitsuhaSim]"' | sed -n 's/^.*\[MitsuhaSim\] //p'
    exit
    ;;
build) ;;
*)
    xcrun simctl spawn "$udid" notifyutil -p "mitsuha.$command"
    exit
    ;;
esac

build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
target=arm64-apple-ios15.0-simulator
flags=(-target $target -isysroot "$sdk" -fobjc-arc -O2 -g -Wno-unguarded-availability-new
       -I"$THEOS/vendor/include" -I"$THEOS/include" -I"$library" -I"$repository/Springboard"
       '-DTHEOS_PACKAGE_INSTALL_PREFIX=""'
       -DMRMediaRemoteGetNowPlayingApplicationIsPlaying=SimulatorIsPlaying)

for file in "$library"/*.m "$repository"/Springboard/*.m "$repository"/Tests/*.m; do
    xcrun --sdk iphonesimulator clang "${flags[@]}" -c "$file" -o "$build/$(basename "$file").o"
done
for file in "$repository"/Springboard/*.xm; do
    name=$build/$(basename "$file")
    # The generator that needs no Substrate.
    "$THEOS/bin/logos.pl" -c generator=internal -c warnings=none "$file" > "$name.mm"
    xcrun --sdk iphonesimulator clang++ "${flags[@]}" -std=gnu++17 -c "$name.mm" -o "$name.o"
done
xcrun swiftc -target $target -sdk "$sdk" -O -module-name libmitsuhaforever -parse-as-library \
    -import-objc-header "$library/libmitsuhaforever-Bridging-Header.h" \
    -whole-module-optimization -emit-library "$library"/*.swift "$build"/*.o \
    -framework UIKit -framework QuartzCore -framework ImageIO -lc++ \
    -Xlinker -undefined -Xlinker dynamic_lookup -o "$build/MitsuhaSimulator.dylib"
codesign -f -s - "$build/MitsuhaSimulator.dylib"

rm -f "$installed.dylib"
cp "$build/MitsuhaSimulator.dylib" "$installed.dylib"
echo '{ Filter = { Bundles = ( "com.apple.springboard" ); }; }' > "$installed.plist"
xcrun simctl spawn "$udid" launchctl setenv DYLD_INSERT_LIBRARIES /opt/simject/simject.dylib
respring
