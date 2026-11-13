import QtQuick
import org.kde.bluezqt as BluezQt

/*
 * BluetoothModule.qml
 * Bluetooth adapter state and safely derived connected devices (BUG-028).
 */
BaseModule {
    id: btMod
    moduleId: "bluetooth"
    priority: 1
    preferredAccentColor: host ? host.cCyan : "#5cf2ff"

    readonly property bool isOperational: BluezQt.Manager ? BluezQt.Manager.bluetoothOperational : false
    readonly property bool isBluetoothBlocked: BluezQt.Manager ? BluezQt.Manager.bluetoothBlocked : false

    // Safely derive connected devices from BluezQt.Manager.devices list
    readonly property var connectedDevices: {
        if (!BluezQt.Manager || !BluezQt.Manager.devices) return [];
        var list = [];
        var devs = BluezQt.Manager.devices;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) {
                list.push(devs[i]);
            }
        }
        return list;
    }

    readonly property bool hasConnectedDevices: connectedDevices.length > 0
    readonly property int deviceCount: connectedDevices.length

    readonly property string statusText: {
        if (!isOperational || isBluetoothBlocked) return "Bluetooth Off";
        if (hasConnectedDevices) {
            var first = connectedDevices[0];
            var devName = (first && first.name) ? first.name : "Device";
            return deviceCount > 1 ? devName + " (+" + (deviceCount - 1) + ")" : devName;
        }
        return "Bluetooth On";
    }

    function toggleBluetooth() {
        if (!BluezQt.Manager) return;
        BluezQt.Manager.bluetoothBlocked = !BluezQt.Manager.bluetoothBlocked;
    }
}
