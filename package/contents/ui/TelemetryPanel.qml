import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property var n
    spacing: n.compactLayout ? 8 : 12
    function available(value) { return typeof value === "number" && isFinite(value) && value >= 0 }
    function reading(value, unit) { return available(value) ? Math.round(value) + unit : "Unavailable" }
    function fanReading(value) {
        if (!available(value)) return "Unavailable"
        const rpm = Math.round(value)
        return rpm <= 0 ? "Off" : rpm + " rpm"
    }
    function uptime(value) {
        if (!available(value)) return "Unavailable"
        const minutes = Math.floor(value / 60)
        const hours = Math.floor(minutes / 60)
        return (hours >= 24 ? Math.floor(hours / 24) + "d " : "") + (hours % 24) + "h " + (minutes % 60) + "m"
    }
    component Caption: Text {
        color: panel.n.cDim
        font.pixelSize: 13
        textFormat: Text.PlainText
    }
    component Metric: ColumnLayout {
        required property string label
        required property var thermal
        required property var load
        property bool sleeping: false
        property string thermalState: ""
        spacing: 2
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Caption { text: label }
        Text {
            text: sleeping ? "Idle" : panel.available(thermal) && thermal > 0 ? Math.round(thermal) + "°" : "—"
            color: panel.n.cText
            font.pixelSize: 40
            font.weight: Font.Light
            font.family: panel.n.monoFont
            Accessible.name: sleeping ? label + " sleeping, low power"
                           : text === "—" ? label + " temperature unavailable"
                           : label + " temperature " + Math.round(thermal) + " degrees Celsius"
        }
        Caption { text: sleeping ? "Low power" : panel.available(load) ? Math.round(load) + "% load" : "Load unavailable" }
        Caption { visible: !sleeping && (thermalState.length > 0 || !panel.available(thermal) || thermal <= 0); text: thermalState || "No thermal reading"; color: thermalState === "Critical" ? panel.n.cHot : thermalState === "Elevated" ? panel.n.cWarn : panel.n.cDim; font.pixelSize: 12 }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: panel.n.enableSystemMonitor !== false
        spacing: 18
        Metric { label: "CPU"; thermalState: panel.n.cpuThermalState || ""; thermal: panel.n.v_cpuTemp; load: panel.n.v_cpuUse }
        Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: panel.n.cRaised; Accessible.ignored: true }
        Metric { label: "GPU"; sleeping: !!panel.n.gpuSleeping; thermal: panel.n.hasGpu ? panel.n.v_gpuTemp : null; load: panel.n.hasGpu ? panel.n.v_gpuUse : null }
    }
    Caption { visible: panel.n.enableSystemMonitor === false; text: "System monitoring is disabled." }
    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: panel.n.cRaised; visible: panel.n.enableSystemMonitor !== false; Accessible.ignored: true }
    component Reading: RowLayout {
        property string label
        property string value
        property bool dimmed: false
        Layout.fillWidth: true
        Accessible.role: Accessible.StaticText
        Accessible.name: label + " " + value
        Caption { text: label; Layout.fillWidth: true; Accessible.ignored: true }
        Text { text: value; font.family: panel.n.monoFont; font.pixelSize: 14; color: dimmed ? panel.n.cDim : panel.n.cText; Accessible.ignored: true }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: panel.n.enableSystemMonitor !== false
        spacing: 7
        Reading { label: "Memory"; value: panel.available(panel.n.v_ramUsed) ? (panel.n.v_ramUsed / 1073741824).toFixed(1) + " GiB" + (panel.available(panel.n.v_ramPct) ? " · " + Math.round(panel.n.v_ramPct) + "%" : "") : "Unavailable" }
        Reading { label: "Uptime"; value: panel.uptime(panel.n.v_uptime) }
        Reading { visible: panel.n.hasSsd; label: "SSD temperature"; value: panel.reading(panel.n.v_ssdTemp, " °C") }
        Reading { visible: panel.n.hasFan; label: "Fan speed"; value: panel.fanReading(panel.n.v_fan); dimmed: !panel.available(panel.n.v_fan) || Math.round(panel.n.v_fan) <= 0 }
        Reading { visible: panel.n.hasBattery && panel.n.enableBattery; label: "Battery"; value: panel.reading(panel.n.v_batPct, "%") }
        Reading { visible: !!panel.n.dockerModule && panel.n.dockerModule.isRunning; label: "Docker"; value: panel.n.dockerModule ? panel.n.dockerModule.statusText : "" }
    }
}
