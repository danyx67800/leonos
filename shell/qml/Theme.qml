// LeonOS theme bridge for QML.
// Values mirror design/tokens/leonos.tokens.json (source of truth:
// docs/DESIGN.md sections 3-6). scripts/check-shell-tokens.py verifies that
// the colours below match the token file; change both together.
//
// Phase 4 adds a UI scale factor: every size token is the logical design
// value multiplied by `scale`. The window stays 1440x900 and layouts reflow;
// --scale 1.5 in CI is the 150% test in docs/design-review.md.

import QtQuick

QtObject {
    id: theme

    // "light" | "dark" | "high-contrast"
    property string mode: (typeof Startup !== "undefined" && Startup.theme) ? Startup.theme : "light"
    // 1.0 = 100%, 1.5 = 150% (docs/DESIGN.md section 4)
    property real scale: (typeof Startup !== "undefined" && Startup.scale) ? Startup.scale : 1.0
    // Headless (CI screenshots): no real pointer, so pointer hover is off.
    // Review shots use explicit preview states instead.
    readonly property bool headless: (typeof Startup !== "undefined" && Startup.headless) ? Startup.headless : false
    readonly property bool dark: mode === "dark"
    readonly property bool hc: mode === "high-contrast"

    function px(value) { return Math.round(value * scale) }

    // Surfaces
    readonly property color surface0: hc ? "#000000" : (dark ? "#17181a" : "#f4f3f0")
    readonly property color surface1: hc ? "#0a0a0a" : (dark ? "#212226" : "#ffffff")
    readonly property color surface2: hc ? "#1a1a1a" : (dark ? "#2a2b30" : "#eceae5")
    readonly property color surface3: hc ? "#2e2e2e" : (dark ? "#3a3b41" : "#dddad2")

    // Text
    readonly property color textPrimary: hc ? "#ffffff" : (dark ? "#f2f1ed" : "#1b1c1e")
    readonly property color textSecondary: hc ? "#e8e8e8" : (dark ? "#b9b7b0" : "#55534e")
    readonly property color textDisabled: hc ? "#9a9a9a" : (dark ? "#7a7871" : "#86837c")

    // Accent (forest green) and states
    readonly property color accent: hc ? "#7dffc4" : (dark ? "#3ecf8e" : "#0b6e4f")
    readonly property color accentOn: hc ? "#000000" : (dark ? "#06281c" : "#ffffff")
    readonly property color accentSoft: hc ? "#0d2b1e" : (dark ? "#1b3a2d" : "#d9ede4")
    readonly property color border: hc ? "#e8e8e8" : (dark ? "#45474e" : "#c9c6bb")
    readonly property color danger: hc ? "#ffb4ac" : (dark ? "#f2b8b5" : "#b3261e")
    readonly property color warning: hc ? "#ffd28a" : (dark ? "#ffd28a" : "#8a5a00")

    // Type (logical sizes from docs/DESIGN.md section 4)
    readonly property string fontSans: "IBM Plex Sans"
    readonly property string fontMono: "IBM Plex Mono"
    readonly property int textCaption: px(12)
    readonly property int textBody: px(14)
    readonly property int textTitle: px(17)
    readonly property int textDisplay: px(26)

    // Space (4px logical scale, then multiplied by the UI scale)
    readonly property int space1: px(4)
    readonly property int space2: px(8)
    readonly property int space3: px(12)
    readonly property int space4: px(16)
    readonly property int space6: px(24)
    readonly property int space8: px(32)
    readonly property int space12: px(48)

    // Radii (only three values)
    readonly property int radius0: 0
    readonly property int radius1: px(6)
    readonly property int radius2: px(12)

    // Motion (ms)
    readonly property int motionMicro: 150
    readonly property int motionPanel: 250
}
