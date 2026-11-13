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
    property real parallaxProgress: 0
    property real zoomProgress: 0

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

    // 4. Parallax Reveal Animation (Multi-plane depth reveal with curtain glide & shadow edge)
    NumberAnimation {
        id: parallaxAnim
        target: transWindow
        property: "parallaxProgress"
        from: 0.0
        to: 1.0
        duration: 950
        easing.type: Easing.OutCubic
        onFinished: transWindow.finishTransition()
    }

    // 5. Zoom Out Animation (Cinematic pull-back / receding depth zoom)
    NumberAnimation {
        id: zoomAnim
        target: transWindow
        property: "zoomProgress"
        from: 0.0
        to: 1.0
        duration: 900
        easing.type: Easing.OutCubic
        onFinished: transWindow.finishTransition()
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

    // 4. Parallax Reveal (Cinematic depth curtain unveiling the new wallpaper)
    Item {
        id: parallaxLayer
        anchors.fill: parent
        visible: transWindow.currentType === "parallax"

        // Outgoing Wallpaper: glides slowly leftward (-18%) while gently receding into depth (scale 1.0 -> 0.96, opacity 1.0 -> 0.55)
        Item {
            anchors.fill: parent
            clip: true

            Image {
                anchors.fill: parent
                source: transWindow.oldWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
                x: -parent.width * 0.18 * transWindow.parallaxProgress
                scale: 1.0 - (0.04 * transWindow.parallaxProgress)
                opacity: 1.0 - (0.45 * transWindow.parallaxProgress)
                transformOrigin: Item.Center
            }

            // Depth vignette over outgoing layer as it recedes
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.35 * transWindow.parallaxProgress
            }
        }

        // Incoming Wallpaper: reveals through an expanding horizontal curtain
        // Inside, the incoming image has its own opposing parallax glide (-32% -> 0) and settling scale (1.05 -> 1.00)
        Item {
            id: parallaxCurtain
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width * transWindow.parallaxProgress
            clip: true

            Image {
                id: parallaxNewImg
                width: transWindow.width
                height: transWindow.height
                x: -(transWindow.width * (1.0 - transWindow.parallaxProgress) * 0.32)
                y: 0
                source: transWindow.newWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                scale: 1.05 - (0.05 * transWindow.parallaxProgress)
                transformOrigin: Item.Center
                asynchronous: false
                cache: true
            }

            // Leading Edge Shadow (soft drop-shadow projecting leftward from the reveal edge)
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 32
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: "#90000000" }
                }
            }

            // Razor-thin specular highlight line on the leading reveal edge
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 1.5
                color: Qt.rgba(1.0, 1.0, 1.0, 0.4 * (1.0 - transWindow.parallaxProgress))
            }
        }
    }

    // 5. Zoom Out (Outgoing recedes into distance, incoming zooms out to 1.0)
    Item {
        id: zoomLayer
        anchors.fill: parent
        visible: transWindow.currentType === "zoom"

        // Incoming Wallpaper: enters from scale 1.12 settling down to 1.00 as it fades in
        Image {
            anchors.fill: parent
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: transWindow.zoomProgress
            scale: 1.12 - (0.12 * transWindow.zoomProgress)
            transformOrigin: Item.Center
            asynchronous: false
            cache: true
        }

        // Outgoing Wallpaper: recedes backwards (scale 1.00 -> 0.78, fading out with depth darkening)
        Item {
            anchors.fill: parent
            opacity: 1.0 - transWindow.zoomProgress
            scale: 1.0 - (0.22 * transWindow.zoomProgress)
            transformOrigin: Item.Center

            Image {
                anchors.fill: parent
                source: transWindow.oldWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
            }

            // Darkening depth veil as it recedes into the distance
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.5 * transWindow.zoomProgress
            }
        }
    }

    function startTransition(oldPath, newPath, type, onReady) {
        if (!newPath) return;

        oldWallpaperUrl = (oldPath && oldPath.indexOf("://") !== -1) ? oldPath : (oldPath ? ("file://" + oldPath) : "");
        newWallpaperUrl = (newPath.indexOf("://") !== -1) ? newPath : ("file://" + newPath);

        var t = type || "circle";
        if (t === "random") {
            var options = ["circle", "slide", "dissolve", "parallax", "zoom"];
            t = options[Math.floor(Math.random() * options.length)];
        }
        currentType = t;

        circleRadius = 0;
        slideX = width > 0 ? width : Screen.width;
        oldSlideX = 0;
        dissolveProgress = 0;
        parallaxProgress = 0;
        zoomProgress = 0;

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
        } else if (currentType === "parallax") {
            parallaxAnim.restart();
        } else if (currentType === "zoom") {
            zoomAnim.restart();
        } else {
            circleAnim.restart();
        }
    }
}

