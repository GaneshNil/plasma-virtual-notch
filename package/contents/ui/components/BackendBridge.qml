import QtQuick
import QtCore

/*
 * BackendBridge.qml
 * Full two-way execution bridge connecting QML to control_bridge.py:
 * - Session token authentication (X-VirtualNotch-Token)
 * - Availability state tracking (available / lastError)
 * - Confirm-then-update protocol (BUG-010: no false success)
 * - Dynamic polling backoff when collapsed or unreachable (BUG-009)
 * - Real system synchronization for Brightness, Power Profiles, Clipboard & Wallpapers
 */
QtObject {
    id: bridge

    readonly property string apiBase: "http://127.0.0.1:19842"

    // Operational state
    property bool available: false
    property string lastError: ""
    property string token: ""
    property bool tokenLoaded: false

    // System values (null / empty when service unavailable)
    property var powerProfile: null
    property var brightnessPct: null
    property var clipboardHistory: []
    property var wifiEnabled: null
    property var btPowered: null
    property bool dockerRunning: false
    property string dockerStatus: "Docker Stopped"
    property var servicesAvailable: ({})

    // Wallpaper state
    property var wallpapers: []
    property string currentWallpaper: ""
    property string wallpaperSearch: ""
    property bool isLoadingWallpapers: false

    readonly property var filteredWallpapers: {
        if (!wallpapers || wallpapers.length === 0) return [];
        if (!wallpaperSearch || wallpaperSearch.trim() === "") return wallpapers;
        var query = wallpaperSearch.trim().toLowerCase();
        return wallpapers.filter(function(item) {
            return (item.name && item.name.toLowerCase().indexOf(query) !== -1) ||
                   (item.filename && item.filename.toLowerCase().indexOf(query) !== -1);
        });
    }

    // Load session token from secure local runtime path
    function ensureToken(callback) {
        if (token.length > 0) {
            if (callback) callback(token);
            return;
        }

        // Potential token locations
        var candidates = [];
        try {
            var rt = StandardPaths.writableLocation(StandardPaths.RuntimeLocation).toString().replace(/^file:\/\//, "");
            if (rt) candidates.push("file://" + rt + "/virtualnotch/bridge.token");
            var cfg = StandardPaths.writableLocation(StandardPaths.ConfigLocation).toString().replace(/^file:\/\//, "");
            if (cfg) candidates.push("file://" + cfg + "/virtualnotch/bridge.token");
            var appData = StandardPaths.writableLocation(StandardPaths.AppDataLocation).toString().replace(/^file:\/\//, "");
            if (appData) candidates.push("file://" + appData + "/bridge.token");
            var home = StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace(/^file:\/\//, "");
            if (home) {
                candidates.push("file://" + home + "/.config/virtualnotch/bridge.token");
                candidates.push("file://" + home + "/.local/share/virtualnotch/bridge.token");
            }
        } catch (e) {}

        candidates.push("file:///run/user/1000/virtualnotch/bridge.token");
        candidates.push("file:///home/ganesh/.config/virtualnotch/bridge.token");
        candidates.push("file:///home/ganesh/.local/share/virtualnotch/bridge.token");
        candidates.push("file:///tmp/virtualnotch-1000/bridge.token");

        function tryNext(index) {
            if (index >= candidates.length) {
                bridge.lastError = "Could not read session token";
                if (callback) callback("");
                return;
            }
            var xhr = new XMLHttpRequest();
            xhr.open("GET", candidates[index], true);
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.responseText && xhr.responseText.trim().length >= 32) {
                        bridge.token = xhr.responseText.trim();
                        bridge.tokenLoaded = true;
                        if (callback) callback(bridge.token);
                    } else {
                        tryNext(index + 1);
                    }
                }
            };
            xhr.onerror = function() {
                tryNext(index + 1);
            };
            xhr.send();
        }

        tryNext(0);
    }

    // Adaptive auto-refresh timer (back off when offline or idle)
    property var syncTimer: Timer {
        interval: bridge.available ? 4000 : 8000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            bridge.loadState();
            if (bridge.available && bridge.wallpapers.length === 0 && !bridge.isLoadingWallpapers) {
                bridge.loadWallpapers();
            }
        }
    }

    function httpGet(endpoint, callback) {
        ensureToken(function(authToken) {
            var xhr = new XMLHttpRequest();
            xhr.open("GET", apiBase + endpoint, true);
            if (authToken) {
                xhr.setRequestHeader("X-VirtualNotch-Token", authToken);
            }
            xhr.timeout = 3000;
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.status === 200) {
                        try {
                            var res = JSON.parse(xhr.responseText);
                            bridge.available = true;
                            bridge.lastError = "";
                            if (callback) callback(null, res);
                        } catch (e) {
                            bridge.lastError = "JSON parse error";
                            if (callback) callback(e, null);
                        }
                    } else {
                        bridge.available = (xhr.status !== 0);
                        bridge.lastError = "HTTP " + xhr.status;
                        if (callback) callback("HTTP " + xhr.status, null);
                    }
                }
            };
            xhr.onerror = function() {
                bridge.available = false;
                bridge.lastError = "Connection refused";
                if (callback) callback("Network error", null);
            };
            xhr.send();
        });
    }

    function httpPost(endpoint, data, callback) {
        ensureToken(function(authToken) {
            var xhr = new XMLHttpRequest();
            xhr.open("POST", apiBase + endpoint, true);
            xhr.setRequestHeader("Content-Type", "application/json");
            if (authToken) {
                xhr.setRequestHeader("X-VirtualNotch-Token", authToken);
            }
            xhr.timeout = 6000;
            xhr.onreadystatechange = function() {
                if (xhr.readyState === XMLHttpRequest.DONE) {
                    if (xhr.status === 200) {
                        try {
                            var res = JSON.parse(xhr.responseText);
                            bridge.available = true;
                            bridge.lastError = "";
                            if (callback) callback(null, res);
                        } catch (e) {
                            bridge.lastError = "JSON parse error";
                            if (callback) callback(e, null);
                        }
                    } else {
                        bridge.lastError = "HTTP " + xhr.status;
                        if (callback) callback("HTTP " + xhr.status, null);
                    }
                }
            };
            xhr.onerror = function() {
                bridge.available = false;
                bridge.lastError = "Connection refused";
                if (callback) callback("Network error", null);
            };
            xhr.send(JSON.stringify(data || {}));
        });
    }

    function loadState() {
        httpGet("/api/state", function(err, res) {
            if (!err && res) {
                if (res.services_available) bridge.servicesAvailable = res.services_available;
                if (res.power_profile !== undefined) bridge.powerProfile = res.power_profile;
                if (res.brightness_pct !== undefined) bridge.brightnessPct = res.brightness_pct;
                if (res.clipboard_history !== undefined) bridge.clipboardHistory = res.clipboard_history;
                if (res.wifi_enabled !== undefined) bridge.wifiEnabled = res.wifi_enabled;
                if (res.bt_powered !== undefined) bridge.btPowered = res.bt_powered;
                if (res.docker !== undefined && res.docker) {
                    bridge.dockerRunning = !!res.docker.running;
                    bridge.dockerStatus = res.docker.status || (res.docker.running ? "Docker Running" : "Docker Stopped");
                }
                if (res.current_wallpaper !== undefined) bridge.currentWallpaper = res.current_wallpaper;
            }
        });
    }

    function loadWallpapers() {
        isLoadingWallpapers = true;
        httpGet("/api/wallpapers", function(err, res) {
            isLoadingWallpapers = false;
            if (!err && res) {
                if (res.wallpapers) bridge.wallpapers = res.wallpapers;
                if (res.current_wallpaper) bridge.currentWallpaper = res.current_wallpaper;
            }
        });
    }

    // Confirm-then-update protocol (BUG-010: only update state upon true confirmation)
    function setWallpaper(path) {
        if (!path) return;
        httpPost("/api/set_wallpaper", { path: path }, function(err, res) {
            if (!err && res && res.ok === true) {
                bridge.currentWallpaper = res.path || path;
                bridge.loadState();
            } else {
                bridge.lastError = (res && res.error) ? res.error : "Failed setting wallpaper";
            }
        });
    }

    function setBrightness(pct) {
        var oldVal = brightnessPct;
        httpPost("/api/set_brightness", { pct: pct }, function(err, res) {
            if (!err && res && res.ok === true && res.brightness_pct !== undefined) {
                bridge.brightnessPct = res.brightness_pct;
            } else {
                bridge.brightnessPct = oldVal; // Rollback
                bridge.lastError = (res && res.error) ? res.error : "Failed setting brightness";
            }
        });
    }

    function setPowerProfile(profile) {
        var oldVal = powerProfile;
        httpPost("/api/set_power_profile", { profile: profile }, function(err, res) {
            if (!err && res && res.ok === true && res.power_profile) {
                bridge.powerProfile = res.power_profile;
            } else {
                bridge.powerProfile = oldVal; // Rollback
                bridge.lastError = (res && res.error) ? res.error : "Failed setting power profile";
            }
        });
    }

    function copyClipboard(text) {
        httpPost("/api/copy_clipboard", { text: text }, function(err, res) {
            if (!err && res && res.ok === true) {
                bridge.loadState();
            }
        });
    }

    function clearClipboard() {
        httpPost("/api/clear_clipboard", {}, function(err, res) {
            if (!err && res && res.ok === true) {
                bridge.clipboardHistory = [];
            }
        });
    }
}
