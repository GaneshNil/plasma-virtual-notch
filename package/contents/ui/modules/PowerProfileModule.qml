import QtQuick

/*
 * PowerProfileModule.qml
 * Switches between Power Saver, Balanced and Performance modes directly bound to net.hadess.PowerProfiles (BUG-012).
 */
BaseModule {
    id: powerMod
    moduleId: "power"
    priority: 1
    preferredAccentColor: host ? host.cAccent : "#c77dff"

    readonly property bool available: host && host.backendBridge && host.backendBridge.powerProfile !== null
    readonly property string currentProfile: (host && host.backendBridge && host.backendBridge.powerProfile) ? host.backendBridge.powerProfile : "balanced"

    function cycleProfile() {
        if (currentProfile === "power-saver") setProfile("balanced");
        else if (currentProfile === "balanced") setProfile("performance");
        else setProfile("power-saver");
    }

    function setProfile(p) {
        if (host && host.backendBridge) {
            host.backendBridge.setPowerProfile(p);
        }
    }
}
