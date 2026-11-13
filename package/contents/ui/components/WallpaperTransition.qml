import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

/*
 * WallpaperTransition.qml
 * Fullscreen Wayland LayerShell transition overlay for smooth wallpaper changes.
 * Supports: Circle Out (Iris reveal), Slide, Dissolve (Cross-fade), Shake (Kinetic settle).
 */
Window {
    id: transWindow
    property var host // Root PlasmoidItem

    // Non-interactive click-through overlay on LayerBottom (directly over desktop background)
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    color: "transparent"
    visible: isRunning

    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false
    LayerShell.Window.scope: "virtualnotch-wallpaper-transition"

    property string oldWallpaperUrl: ""
    property string newWallpaperUrl: ""
    property string currentType: "circle"
    property bool isRunning: false

    // Animation progress properties
    property real circleRadius: 0
    property real slideX: 0
    property real oldSlideX: 0
    property real dissolveProgress: 0
    property real shakeOffset: 0
    property real shakeRotation: 0
    property real shakeFlash: 0

    readonly property real maxRadius: Math.ceil(Math.sqrt(Math.pow(width / 2, 2) + Math.pow(height / 2, 2)) * 1.08)

    // 1. Circle Out Animation (Smooth expanding aperture)
    NumberAnimation {
        id: circleAnim
        target: transWindow
        property: "circleRadius"
        from: 0
        to: transWindow.maxRadius
        duration: 900
        easing.type: Easing.InOutCubic
        onFinished: transWindow.finishTransition()
    }

    // 2. Slide Animation (Smooth horizontal translation with parallax)
    ParallelAnimation {
        id: slideAnim
        NumberAnimation {
            target: transWindow
            property: "slideX"
            from: transWindow.width
            to: 0
            duration: 850
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: transWindow
            property: "oldSlideX"
            from: 0
            to: -transWindow.width * 0.32
            duration: 850
            easing.type: Easing.OutCubic
        }
        onFinished: transWindow.finishTransition()
    }

    // 3. Dissolve Animation (Cross-fade with cinematic micro-zoom)
    NumberAnimation {
        id: dissolveAnim
        target: transWindow
        property: "dissolveProgress"
        from: 0.0
        to: 1.0
        duration: 950
        easing.type: Easing.InOutCubic
        onFinished: transWindow.finishTransition()
    }

    // 4. Shake Animation (Kinetic snappy slide + elastic settling oscillation)
    SequentialAnimation {
        id: shakeAnim

        ParallelAnimation {
            NumberAnimation {
                target: transWindow
                property: "slideX"
                from: transWindow.width * 0.32
                to: 0
                duration: 240
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: transWindow
                property: "shakeFlash"
                from: 0.35
                to: 0.0
                duration: 240
                easing.type: Easing.OutQuad
            }
        }

        ParallelAnimation {
            SequentialAnimation {
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: -24; duration: 45; easing.type: Easing.OutQuad }
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: 18; duration: 50; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: -12; duration: 55; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: 7; duration: 60; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: -3; duration: 65; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeOffset"; to: 0; duration: 70; easing.type: Easing.OutQuad }
            }
            SequentialAnimation {
                NumberAnimation { target: transWindow; property: "shakeRotation"; to: -0.8; duration: 45; easing.type: Easing.OutQuad }
                NumberAnimation { target: transWindow; property: "shakeRotation"; to: 0.6; duration: 50; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeRotation"; to: -0.4; duration: 55; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeRotation"; to: 0.2; duration: 60; easing.type: Easing.InOutQuad }
                NumberAnimation { target: transWindow; property: "shakeRotation"; to: 0.0; duration: 70; easing.type: Easing.OutQuad }
            }
        }

        ScriptAction { script: transWindow.finishTransition() }
    }

    function finishTransition() {
        cleanupTimer.restart();
    }

    Timer {
        id: cleanupTimer
        interval: 120
        repeat: false
        onTriggered: {
            transWindow.isRunning = false;
        }
    }

    // ----------------- Visual Transition Rendering -----------------

    // Fallback base
    Image {
        id: oldBase
        anchors.fill: parent
        source: transWindow.oldWallpaperUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: true
        visible: transWindow.currentType !== "slide" && transWindow.currentType !== "dissolve"
    }

    // 1. Circle Out (Iris / Expanding Aperture)
    Item {
        id: circleLayer
        anchors.fill: parent
        visible: transWindow.currentType === "circle"

        Image {
            anchors.fill: parent
            source: transWindow.oldWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: true
        }

        Rectangle {
            id: circleAperture
            x: (parent.width - width) / 2
            y: (parent.height - height) / 2
            width: transWindow.circleRadius * 2
            height: transWindow.circleRadius * 2
            radius: transWindow.circleRadius
            clip: true
            color: "transparent"

            Image {
                x: -circleAperture.x
                y: -circleAperture.y
                width: transWindow.width
                height: transWindow.height
                source: transWindow.newWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
            }
        }
    }

    // 2. Slide (Smooth horizontal push with parallax and shadow)
    Item {
        id: slideLayer
        anchors.fill: parent
        visible: transWindow.currentType === "slide"

        Image {
            id: oldSlideImg
            x: transWindow.oldSlideX
            y: 0
            width: transWindow.width
            height: transWindow.height
            source: transWindow.oldWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: 1.0 - (transWindow.slideX / transWindow.width) * 0.4
            asynchronous: false
            cache: true
        }

        Image {
            id: newSlideImg
            x: transWindow.slideX
            y: 0
            width: transWindow.width
            height: transWindow.height
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: true

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 20
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#70000000" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }
    }

    // 3. Dissolve (Cinematic cross-fade with scale settle)
    Item {
        id: dissolveLayer
        anchors.fill: parent
        visible: transWindow.currentType === "dissolve"

        Image {
            anchors.fill: parent
            source: transWindow.oldWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: 1.0 - transWindow.dissolveProgress
            asynchronous: false
            cache: true
        }

        Image {
            anchors.fill: parent
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: transWindow.dissolveProgress
            scale: 1.04 - (0.04 * transWindow.dissolveProgress)
            asynchronous: false
            cache: true
        }
    }

    // 4. Shake (Kinetic dynamic impact)
    Item {
        id: shakeLayer
        anchors.fill: parent
        visible: transWindow.currentType === "shake"

        Item {
            anchors.fill: parent
            x: transWindow.slideX + transWindow.shakeOffset
            rotation: transWindow.shakeRotation
            transformOrigin: Item.Center

            Image {
                anchors.fill: parent
                source: transWindow.newWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
            }

            Rectangle {
                anchors.fill: parent
                color: "#ffffff"
                opacity: transWindow.shakeFlash
            }
        }
    }

    function startTransition(oldPath, newPath, type, onReady) {
        if (!newPath) return;

        oldWallpaperUrl = (oldPath && oldPath.indexOf("://") !== -1) ? oldPath : (oldPath ? ("file://" + oldPath) : "");
        newWallpaperUrl = (newPath.indexOf("://") !== -1) ? newPath : ("file://" + newPath);

        var t = type || "circle";
        if (t === "random") {
            var options = ["circle", "slide", "dissolve", "shake"];
            t = options[Math.floor(Math.random() * options.length)];
        }
        currentType = t;

        circleRadius = 0;
        slideX = width > 0 ? width : Screen.width;
        oldSlideX = 0;
        dissolveProgress = 0;
        shakeOffset = 0;
        shakeRotation = 0;
        shakeFlash = 0;

        isRunning = true;

        if (onReady) {
            Qt.callLater(onReady);
        }

        if (currentType === "circle") {
            circleAnim.restart();
        } else if (currentType === "slide") {
            slideAnim.restart();
        } else if (currentType === "dissolve") {
            dissolveAnim.restart();
        } else if (currentType === "shake") {
            shakeAnim.restart();
        } else {
            circleAnim.restart();
        }
    }
}

