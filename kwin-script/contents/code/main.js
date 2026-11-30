// Virtual Notch hover detector.
// The notch overlay ignores the mouse (so tabs underneath stay clickable); this script
// watches the cursor and tells the widget only when the hover *zone* changes:
//   0 = away
//   1 = approaching / on the notch  -> notch slides away so the browser tabs under it show
//   3 = pushed against the top screen edge above the notch -> (after a dwell) opens the card
//   2 = over the expanded card area (keeps it open)
const NOTCH_W = 260, NOTCH_H = 34;
const NEAR_X = 30, NEAR_Y = 14;   // extra margin so it moves away just before you reach it
const EDGE = 2;                   // top-edge hot zone height (px)
const DWELL_TOLERANCE = 10;       // vertical hysteresis while dwelling so minor jitter won't cancel dwell
// Expanded card hot zone: covers standard stats/media/controls card (390px)
// as well as the wallpaper gallery and custom configured widths.
const CARD_W = 580, CARD_H = 560;
let level = 0;
let overlay = null;
function identify(window) {
    if (window.caption === "Virtual Notch Capsule" || String(window.resourceName) === "virtual-notch") {
        overlay = window;
    }
}
workspace.stackingOrder.forEach(identify);
workspace.windowAdded.connect(identify);
workspace.windowRemoved.connect(function(window) {
    if (overlay === window) overlay = null;
});

function send(v) {
    callDBus("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell", "evaluateScript",
        "var c=panels().concat(desktops());" +
        "for(var i=0;i<c.length;i++){var w=c[i].widgets('io.github.wnibraj.virtualnotch');" +
        "for(var j=0;j<w.length;j++){w[j].currentConfigGroup=['General'];" +
        "if(Number(w[j].readConfig('hover',0))!==" + v + "){w[j].writeConfig('hover'," + v + ");w[j].reloadConfig();}}}");
}

function computeHoverLevel(p, g, bounds, currentLevel) {
    const centerX = bounds ? (bounds.x + bounds.width / 2) : (g.x + g.width / 2);
    const topY = bounds ? bounds.y : g.y;
    const dx = Math.abs(p.x - centerX);
    const dy = p.y - topY;
    const halfWidth = bounds ? bounds.width / 2 : NOTCH_W / 2;
    const cardHeight = bounds ? bounds.height : CARD_H;
    const isExpanded = !!bounds && bounds.height > (NOTCH_H + NEAR_Y + 20);

    if (isExpanded) {
        const cardHalfW = bounds ? halfWidth : CARD_W / 2;
        if (dy >= 0 && dy <= cardHeight && dx <= cardHalfW) {
            return currentLevel === 3 ? 3 : 2;
        }
        return 0;
    }

    if (dy >= 0 && dx <= halfWidth) {
        if (dy <= EDGE || (currentLevel === 3 && dy <= DWELL_TOLERANCE)) {
            return 3;
        }
    }
    if (dy >= 0 && dy <= NOTCH_H + NEAR_Y && dx <= halfWidth + NEAR_X) {
        return 1;
    }
    return 0;
}

function check() {
    const p = workspace.cursorPos;
    const out = overlay ? overlay.output : workspace.activeScreen;
    if (!out) return;
    const bounds = overlay ? overlay.frameGeometry : null;
    const now = computeHoverLevel(p, out.geometry, bounds, level);
    if (now !== level) { level = now; send(now); }
}

workspace.cursorPosChanged.connect(check);
