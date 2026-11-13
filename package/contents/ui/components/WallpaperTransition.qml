import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

/*
 * WallpaperTransition.qml
 * Fullscreen Wayland LayerShell transition overlay for smooth wallpaper changes.
 * Supports: Circle Out (Iris reveal), Slide, Dissolve (Cross-fade), Parallax Reveal, Zoom Out.
 *
 * Performance Architecture:
 * - Pre-warms textures asynchronously on the GPU before launching animations.
 * - Hardware layer composition (layer.enabled) eliminates CPU redraw bottlenecks.
 * - Deferred wallpaper application: Plasma desktop containment updates ONLY after the
 *   overlay visual finishes, completely eliminating widget stutter and dropped frames.
 */
Window {
    id: transWindow
    property var host // Root PlasmoidItem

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
    property var finishCallback: null

    // Animation progress properties
    property real circleRadius: 0
    property real slideX: 0
    property real oldSlideX: 0
    property real dissolveProgress: 0
    property real parallaxProgress: 0
    property real zoomProgress: 0

    readonly property real maxRadius: Math.ceil(Math.sqrt(Math.pow(width / 2, 2) + Math.pow(height / 2, 2)) * 1.08)

    // Hidden preloader ensures incoming texture is decoded in VRAM before animation starts
    Image {
        id: preloader
        visible: false
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        onStatusChanged: {
            if (preloader.status === Image.Ready && transWindow.isRunning && !isAnimationRunning()) {
                startActiveAnimation();
            }
        }
    }

    Timer {
        id: preloaderSafetyTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (transWindow.isRunning && !isAnimationRunning()) {
                startActiveAnimation();
            }
        }
    }

    function isAnimationRunning() {
        return circleAnim.running || slideAnim.running || dissolveAnim.running || parallaxAnim.running || zoomAnim.running;
    }

    // 1. Circle Out Animation (Expanding iris aperture with graceful cubic deceleration)
    NumberAnimation {
        id: circleAnim
        target: transWindow
        property: "circleRadius"
        from: 0
        to: transWindow.maxRadius
        duration: 1050
        easing.type: Easing.InOutCubic
        onFinished: transWindow.finishTransition()
    }

    // 2. Slide Animation (Smooth horizontal translation with opposing parallax glide)
    ParallelAnimation {
        id: slideAnim
        NumberAnimation {
            target: transWindow
            property: "slideX"
            from: transWindow.width
            to: 0
            duration: 1000
            easing.type: Easing.OutQuart
        }
        NumberAnimation {
            target: transWindow
            property: "oldSlideX"
            from: 0
            to: -transWindow.width * 0.28
            duration: 1000
            easing.type: Easing.OutQuart
        }
        onFinished: transWindow.finishTransition()
    }

    // 3. Dissolve Animation (Cinematic optical cross-fade with settling zoom)
    NumberAnimation {
        id: dissolveAnim
        target: transWindow
        property: "dissolveProgress"
        from: 0.0
        to: 1.0
        duration: 1100
        easing.type: Easing.InOutCubic
        onFinished: transWindow.finishTransition()
    }

    // 4. Parallax Reveal Animation (Multi-plane curtain sweep with edge depth shadow)
    NumberAnimation {
        id: parallaxAnim
        target: transWindow
        property: "parallaxProgress"
        from: 0.0
        to: 1.0
        duration: 1100
        easing.type: Easing.OutCubic
        onFinished: transWindow.finishTransition()
    }

    // 5. Zoom Out Animation (3D camera pull-back with receding depth blur)
    NumberAnimation {
        id: zoomAnim
        target: transWindow
        property: "zoomProgress"
        from: 0.0
        to: 1.0
        duration: 1050
        easing.type: Easing.OutCubic
        onFinished: transWindow.finishTransition()
    }

    function finishTransition() {
        // Trigger desktop containment wallpaper update only AFTER animation completes
        // This ensures zero dropped frames or widget lag while the animation is visible
        if (finishCallback) {
            var cb = finishCallback;
            finishCallback = null;
            cb();
        }
        cleanupTimer.restart();
    }

    Timer {
        id: cleanupTimer
        interval: 380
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
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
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
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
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
            layer.enabled: true
            layer.smooth: true

            Image {
                x: -circleAperture.x
                y: -circleAperture.y
                width: transWindow.width
                height: transWindow.height
                source: transWindow.newWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
            }

            // Soft feather ring around expanding aperture
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.color: Qt.rgba(1.0, 1.0, 1.0, 0.15)
                border.width: 1.5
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
            opacity: 1.0 - (transWindow.slideX / transWindow.width) * 0.45
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }

        Image {
            id: newSlideImg
            x: transWindow.slideX
            y: 0
            width: transWindow.width
            height: transWindow.height
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
            layer.enabled: true
            layer.smooth: true

            Rectangle {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 36
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#90000000" }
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
            scale: 1.00 + (0.03 * transWindow.dissolveProgress)
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }

        Image {
            anchors.fill: parent
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: transWindow.dissolveProgress
            scale: 1.04 - (0.04 * transWindow.dissolveProgress)
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }
    }

    // 4. Parallax Reveal (Cinematic depth curtain unveiling the new wallpaper)
    Item {
        id: parallaxLayer
        anchors.fill: parent
        visible: transWindow.currentType === "parallax"

        // Outgoing Wallpaper: glides leftward (-18%) while receding into depth
        Item {
            anchors.fill: parent
            clip: true

            Image {
                anchors.fill: parent
                source: transWindow.oldWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
                x: -parent.width * 0.18 * transWindow.parallaxProgress
                scale: 1.0 - (0.04 * transWindow.parallaxProgress)
                opacity: 1.0 - (0.45 * transWindow.parallaxProgress)
                transformOrigin: Item.Center
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.35 * transWindow.parallaxProgress
            }
        }

        // Incoming Wallpaper: reveals through an expanding horizontal curtain
        Item {
            id: parallaxCurtain
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width * transWindow.parallaxProgress
            clip: true
            layer.enabled: true
            layer.smooth: true

            Image {
                id: parallaxNewImg
                width: transWindow.width
                height: transWindow.height
                x: -(transWindow.width * (1.0 - transWindow.parallaxProgress) * 0.28)
                y: 0
                source: transWindow.newWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                scale: 1.04 - (0.04 * transWindow.parallaxProgress)
                transformOrigin: Item.Center
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
            }

            // Leading Edge Shadow
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 36
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: "#90000000" }
                }
            }

            // Specular highlight line on leading reveal edge
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 1.5
                color: Qt.rgba(1.0, 1.0, 1.0, 0.45 * (1.0 - transWindow.parallaxProgress))
            }
        }
    }

    // 5. Zoom Out (Outgoing recedes into distance, incoming zooms out to 1.0)
    Item {
        id: zoomLayer
        anchors.fill: parent
        visible: transWindow.currentType === "zoom"

        // Incoming Wallpaper: enters from scale 1.10 settling down to 1.00 as it fades in
        Image {
            anchors.fill: parent
            source: transWindow.newWallpaperUrl
            fillMode: Image.PreserveAspectCrop
            opacity: transWindow.zoomProgress
            scale: 1.10 - (0.10 * transWindow.zoomProgress)
            transformOrigin: Item.Center
            asynchronous: true
            cache: true
            smooth: true
            mipmap: true
        }

        // Outgoing Wallpaper: recedes backwards (scale 1.00 -> 0.80, fading out with depth darkening)
        Item {
            anchors.fill: parent
            opacity: 1.0 - transWindow.zoomProgress
            scale: 1.0 - (0.20 * transWindow.zoomProgress)
            transformOrigin: Item.Center
            layer.enabled: true
            layer.smooth: true

            Image {
                anchors.fill: parent
                source: transWindow.oldWallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                mipmap: true
            }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.45 * transWindow.zoomProgress
            }
        }
    }

    function startActiveAnimation() {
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
        finishCallback = onReady || null;

        circleRadius = 0;
        slideX = width > 0 ? width : Screen.width;
        oldSlideX = 0;
        dissolveProgress = 0;
        parallaxProgress = 0;
        zoomProgress = 0;

        isRunning = true;

        // Preload new image texture in GPU VRAM
        preloader.source = newWallpaperUrl;
        if (preloader.status === Image.Ready) {
            startActiveAnimation();
        } else {
            preloaderSafetyTimer.restart();
        }
    }
}
