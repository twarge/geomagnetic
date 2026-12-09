#!/bin/zsh
# Regenerates Geomagnetic's screenshots: the iPhone, the iPad in portrait and
# the Mac in light and dark, and the Apple Watch app and its complications.
#
#   Scripts/screenshots.sh [-o <folder>] [--no-build] [--install] [iphone] [ipad] [watch] [macos]
#
# Every shot shows the same data at the same moment. In screenshot mode
# (Sources/ObservatoryCore/ScreenshotMode.swift) the app answers its own data
# requests from the IAGA-2002 files in Resources/ScreenshotData, not the
# network: Fredericksburg (FRD) on 10 October 2026, a day with a moderate
# storm. Its clock stands at $NOW in $ZONE, its cache and selections start
# empty at each launch, and it never touches iCloud. The simulators' status
# bars show the same time and date. With --install the images go into
# docs/screenshots/ as AVIF, where README.md (Geomagnetic's web page) shows
# them. Scripts/screenshots/kit.sh has the rest: the options, where files go,
# and what the Mac shots need. `make screenshots` runs it with --install.
#
# The watch has one appearance, so its shots have no dark version. Its
# complications shot is drawn by the watch app itself
# (Sources/ObservatoryWatch/WatchScreenshotFace.swift): the Field Reading and
# Field Chart complications, from the views and data the complications use,
# on a plain modular face, since nothing puts complications on a real watch
# face headlessly.
#
# Two images in docs/screenshots are still made by hand, and have no dark
# version; they are the ones the website had:
#   - Geomagnetic-iPad is in landscape, and nothing turns a simulator without
#     a window in Xcode 27 (simctl cannot, and iPadOS ignores an app's own
#     request). kit_frame already frames a landscape capture, for when
#     something can.
#   - Geomagnetic-watchOS-corner is the corner complication on an analog
#     face. watchOS draws a corner complication's curved reading itself, so
#     the app cannot draw it as the face does, and no face can be set up
#     headlessly. The image predates the corner's six-hour sparkline.
#
# The Mac's screen has to be unlocked for the Mac shots; the script stops
# with a message if it is not.
set -euo pipefail
cd "${0:A:h}/.."

APP=Geomagnetic
PLATFORMS=(iphone ipad watch macos)
source Scripts/screenshots/kit.sh
kit_start "$@"

APPEARANCES=(light dark)
BUNDLE_ID=com.twarge.observatory
WATCH_ID=com.twarge.observatory.watch
DERIVED=build/ScreenshotsDerivedData
PRODUCTS=$DERIVED/Build/Products
IPHONE="iPhone 17 Pro"                    # 1206x2622, the App Store's 6.3-inch size
IPAD="iPad Pro 13-inch (M5)"              # 2064x2752, the App Store's 13-inch size
WATCH="Apple Watch Series 12 (46mm)"      # 416x496, the 46 mm case the website's shots show
MAC_WINDOW=1080x720                       # the app's default window size, in points

# The moment every shot shows: the last minute in Resources/ScreenshotData.
NOW=2026-10-10T21:41:00-04:00
ZONE=America/New_York
# The same, for the simulators' status bars (an iPad shows the date too).
# simctl takes only this spelling: fractional seconds, and the zone with a colon.
STATUS_TIME=2026-10-10T21:41:00.000-04:00

# The arguments every shot starts with; see ScreenshotMode.swift.
COMMON=(-ScreenshotMode YES -ScreenshotNow $NOW -ScreenshotTimeZone $ZONE
        -ScreenshotObservatory FRD -ScreenshotRange day -ScreenshotElement F
        -AppleLocale en_US -AppleLanguages "(en)")

# One shot per line: platform | shot name | arguments. An empty name is the
# main shot; the names are the ones README.md shows.
IOS_SHOTS=(
    "iPhone||"
    "iPad|tall|"
)
# For the watch: shot name | the clock (empty: painted out) | arguments.
WATCH_SHOTS=(
    "|9:41|-ScreenshotView app"
    "complications||-ScreenshotView complications"
)

# --- Building ------------------------------------------------------------------

if (( KIT_BUILD )); then
    if kit_wants iphone || kit_wants ipad; then
        kit_step "Building for the iOS Simulator"
        xcodebuild -project Geomagnetic.xcodeproj -scheme Observatory -configuration Debug \
            -destination 'generic/platform=iOS Simulator' -derivedDataPath $DERIVED -quiet build
    fi
    if kit_wants watch; then
        kit_step "Building for the watchOS Simulator"
        xcodebuild -project Geomagnetic.xcodeproj -scheme ObservatoryWatch -configuration Debug \
            -destination 'generic/platform=watchOS Simulator' -derivedDataPath $DERIVED -quiet build
    fi
    if kit_wants macos; then
        kit_step "Building for macOS"
        xcodebuild -project Geomagnetic.xcodeproj -scheme Observatory -configuration Debug \
            -destination platform=macOS -derivedDataPath $DERIVED CODE_SIGNING_ALLOWED=NO -quiet build
    fi
fi

# --- Simulators ----------------------------------------------------------------

# sim_prepare <device type> <built .app>: prints the UDID of this app's
# simulator of that type, booted, its status bar at $STATUS_TIME, with a
# fresh install of the app.
sim_prepare() {
    local udid=$(kit_sim "$1")
    xcrun simctl status_bar $udid override --time "$STATUS_TIME" 2>/dev/null || true
    kit_sim_install $udid "$2"
    print -n -- $udid
}

# sim_shot <udid> <bundle id> <out file> <device type> <arguments...>: the
# kit's shot, starting from no saved scene.
sim_shot() {
    local udid=$1 id=$2 out=$3 type=$4; shift 4
    xcrun simctl terminate $udid $id 2>/dev/null || true
    rm -rf "$(kit_sim_data $udid $id)/Library/Saved Application State"
    KIT_SETTLE_DELAY=4 kit_sim_shot $udid $id "$out" "$type" -- $COMMON "$@"
}

ios_shots() {  # <platform> <device type>
    local platform=$1 type=$2 udid look entry shot name arguments
    kit_step "Preparing $APP Screenshots ($type)"
    udid=$(sim_prepare "$type" $PRODUCTS/Debug-iphonesimulator/Geomagnetic.app)
    for look in $APPEARANCES; do
        # Switched with the app closed, and given time to finish redrawing:
        # an app launched straight after the switch can stay black.
        xcrun simctl terminate $udid $BUNDLE_ID 2>/dev/null || true
        kit_sim_appearance $udid $look
        sleep 5
        for entry in $IOS_SHOTS; do
            IFS='|' read -r shot name arguments <<< "$entry"
            [[ $shot == $platform ]] || continue
            kit_step "$platform $look ${name:-main}"
            sim_shot $udid $BUNDLE_ID "$(kit_name $platform "$name" $look)" "$type" ${(s: :)arguments}
        done
    done
    xcrun simctl terminate $udid $BUNDLE_ID 2>/dev/null || true
    kit_sim_appearance $udid light
    xcrun simctl shutdown $udid 2>/dev/null || true
}

kit_wants iphone && ios_shots iPhone "$IPHONE"
kit_wants ipad && ios_shots iPad "$IPAD"

# frame_watch <file name> [<time>]: the watch capture's clock set to <time>,
# or painted out without one (Scripts/screenshots/watch-clock.swift: a watch
# simulator takes no status bar overrides, so its clock shows the Mac's time),
# then kit_frame at the watch's true size. frame-device (KIT_VERSION=1) draws
# a watch's bezel at twice the size of its screen: the watch chrome's
# composite artwork is measured in pixels, not points. So the capture is
# framed at twice its size, pixel for pixel, and the result halved.
frame_watch() {
    local tool=$KIT_WORK/bin/watch-clock
    if [[ ! -x $tool || Scripts/screenshots/watch-clock.swift -nt $tool ]]; then
        swiftc -O -o "$tool" Scripts/screenshots/watch-clock.swift || kit_fail "could not compile watch-clock.swift"
    fi
    "$tool" "$KIT_OUT/capture/$1" "$KIT_WORK/watch-clock.png" ${2:+"$2"}
    magick "$KIT_WORK/watch-clock.png" -filter point -resize 200% "$KIT_WORK/watch-2x.png"
    kit_frame "$KIT_WORK/watch-2x.png" "$WATCH" "$KIT_WORK/watch-2x-framed.png"
    magick "$KIT_WORK/watch-2x-framed.png" -filter box -resize 50% "$KIT_OUT/web/$1"
}

if kit_wants watch; then
    kit_step "Preparing $APP Screenshots ($WATCH)"
    udid=$(sim_prepare "$WATCH" $PRODUCTS/Debug-watchsimulator/ObservatoryWatch.app)
    for entry in $WATCH_SHOTS; do
        IFS='|' read -r name clock arguments <<< "$entry"
        kit_step "watchOS ${name:-app}"
        out=$(kit_name watchOS "$name" light)
        sim_shot $udid $WATCH_ID "$out" "$WATCH" ${(s: :)arguments}
        frame_watch "$out" "$clock"
    done
    xcrun simctl terminate $udid $WATCH_ID 2>/dev/null || true
    xcrun simctl shutdown $udid 2>/dev/null || true
fi

# --- Mac -------------------------------------------------------------------------

if kit_wants macos; then
    # The kit's Mac lock, taken here: kit_mac_lock (KIT_VERSION=1) sets its
    # EXIT trap inside a function, and zsh runs such a trap as the function
    # returns, which would let the lock go at once. Set at the top level, the
    # trap holds the lock until the script exits.
    until mkdir "$KIT_LOCK" 2>/dev/null; do
        holder=$(cat "$KIT_LOCK/pid" 2>/dev/null || true)
        [[ -n $holder ]] && ! kill -0 $holder 2>/dev/null && rm -rf "$KIT_LOCK" && continue
        (( ${waiting:-0} )) || kit_step "Waiting for another app's screenshots to finish with the Mac"
        waiting=1
        sleep 2
    done
    print $$ > "$KIT_LOCK/pid"
    KIT_HAS_LOCK=1
    trap 'rm -rf "$KIT_LOCK"' EXIT INT TERM

    # A locked screen puts loginwindow in front, and the kit then throws
    # every capture away.
    [[ $(lsappinfo info -only name "$(lsappinfo front)") != *loginwindow* ]] \
        || kit_fail "the Mac's screen is locked: unlock it and run '${0:t} --no-build macos'"

    app=$(kit_mac_copy $PRODUCTS/Debug/Geomagnetic.app $BUNDLE_ID.screenshots)
    for look in $APPEARANCES; do
        kit_step "macOS $look main"
        # kit_mac_shot's `pgrep | head` fails under pipefail while the app is
        # still starting.
        set +o pipefail
        kit_mac_shot "$app" "$(kit_name macOS "" $look)" -- \
            $COMMON -ScreenshotWindow $MAC_WINDOW -ScreenshotAppearance $look
        set -o pipefail
    done
    # The copy claims geomagnetic:// links, as the app does: take it out of
    # Launch Services so that widget taps never open it.
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
        -u "$app" 2>/dev/null || true
fi

kit_finish
