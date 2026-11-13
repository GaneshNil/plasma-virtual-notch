import QtQuick

/*
 * BrightnessModule.qml
 * Display backlight control directly bound to confirmed hardware state (BUG-012).
 */
BaseModule {
    id: brightMod
    moduleId: "brightness"
    priority: 1
    preferredAccentColor: host ? host.cWarn : "#ffd75c"

    readonly property bool available: host && host.backendBridge && host.backendBridge.brightnessPct !== null
    readonly property int brightness: (host && host.backendBridge && host.backendBridge.brightnessPct !== null) ? host.backendBridge.brightnessPct : 40

    function setBrightness(pct) {
        var clamped = Math.max(1, Math.min(100, pct));
        if (host && host.backendBridge) {
            host.backendBridge.setBrightness(clamped);
        }
    }
}
