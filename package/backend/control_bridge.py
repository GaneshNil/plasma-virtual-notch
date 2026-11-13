#!/usr/bin/env python3
"""
Dynamic Island Full Two-Way Control Bridge (Hardened Production Architecture)
Connects KDE Plasma QML safely and bidirectionally to:
- net.hadess.PowerProfiles (get/set profile: power-saver, balanced, performance)
- Solid BrightnessControl (get/set brightness via D-Bus)
- Klipper (get history, set clipboard item, clear all history)
- NetworkManager (read real status)
- BlueZ (read real status across adapters)
- Wallpapers (list safe directory, get current, set via script with strict validation)
- Plasmoid toggle (open/close island directly to Wallpapers tab)

Security Properties:
- Bound strictly to 127.0.0.1
- Zero CORS headers (eliminates cross-origin browser access)
- Session token authentication (stored in XDG_RUNTIME_DIR with 0600 permissions)
- Host header and Origin header validation against DNS rebinding
- Strict route table with 404/405 error enforcement
- Content-Length validation with 16 KiB maximum body cap
- Content-Type enforcement (application/json)
- Strict path canonicalization preventing directory traversal & symlink escapes
- Process PID lock and graceful SIGTERM/SIGINT signal handling
- Structured logging to journald/stderr
"""

import sys
import os
import glob
import json
import logging
import signal
import secrets
import subprocess
import urllib.parse
from pathlib import Path
from http.server import HTTPServer, BaseHTTPRequestHandler
from socketserver import ThreadingMixIn

# ----------------- Configuration & Paths -----------------
DEFAULT_PORT = 19842
MAX_BODY_BYTES = 16384  # 16 KiB maximum payload
ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".jxl", ".avif", ".bmp"}

WALLPAPER_DIR = os.path.expanduser(os.environ.get("VIRTUALNOTCH_WALLPAPER_DIR", "~/Pictures/Wallpapers"))
SET_WALLPAPER_SCRIPT = os.path.expanduser(os.environ.get("VIRTUALNOTCH_WALLPAPER_SCRIPT", "~/bin/set-dynamic-wallpaper.sh"))
PLASMA_CONFIG = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")

# Configure structured logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] [DynamicIslandBridge]: %(message)s"
)
logger = logging.getLogger("DynamicIslandBridge")

# Check dbus-python availability at startup
DBUS_AVAILABLE = False
try:
    import dbus
    DBUS_AVAILABLE = True
except ImportError:
    logger.warning("dbus-python is not installed. System D-Bus features will report unavailable. Install python3-dbus via package manager.")

# ----------------- Security: Token & Runtime Path -----------------
def get_runtime_dir():
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR")
    candidates = []
    if runtime_dir and os.path.isdir(runtime_dir):
        candidates.append(os.path.join(runtime_dir, "virtualnotch"))
    candidates.append(os.path.expanduser("~/.config/virtualnotch"))
    candidates.append(f"/tmp/virtualnotch-{os.getuid()}")

    for target in candidates:
        try:
            os.makedirs(target, mode=0o700, exist_ok=True)
            test_file = os.path.join(target, ".perm_test")
            with open(test_file, "w") as fp:
                fp.write("ok")
            os.remove(test_file)
            return target
        except Exception:
            continue
    return f"/tmp/virtualnotch-{os.getuid()}"

def get_or_create_token():
    token_path = os.path.join(get_runtime_dir(), "bridge.token")
    token = None
    if os.path.isfile(token_path):
        try:
            with open(token_path, "r", encoding="utf-8") as fp:
                t = fp.read().strip()
                if t and len(t) >= 32:
                    token = t
        except Exception as e:
            logger.warning(f"Failed to read existing token, generating new: {e}")

    if not token:
        token = secrets.token_urlsafe(32)

    sync_targets = [
        token_path,
        os.path.expanduser("~/.config/virtualnotch/bridge.token"),
        os.path.expanduser("~/.local/share/virtualnotch/bridge.token"),
        f"/tmp/virtualnotch-{os.getuid()}/bridge.token"
    ]
    for target in sync_targets:
        try:
            os.makedirs(os.path.dirname(target), mode=0o700, exist_ok=True)
            flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
            mode = 0o600
            fd = os.open(target, flags, mode)
            with os.fdopen(fd, "w", encoding="utf-8") as fp:
                fp.write(token)
        except Exception as e:
            logger.warning(f"Could not sync token to {target}: {e}")
    return token

SESSION_TOKEN = get_or_create_token()

# ----------------- PID Lock Management -----------------
def acquire_pid_lock():
    pid_file = os.path.join(get_runtime_dir(), "bridge.pid")
    if os.path.isfile(pid_file):
        try:
            with open(pid_file, "r") as fp:
                old_pid = int(fp.read().strip())
            if old_pid > 0 and old_pid != os.getpid():
                try:
                    os.kill(old_pid, 0)
                    logger.warning(f"Found existing instance PID {old_pid}, terminating before taking lock...")
                    os.kill(old_pid, signal.SIGTERM)
                    time.sleep(0.5)
                    try:
                        os.kill(old_pid, signal.SIGKILL)
                    except OSError:
                        pass
                except (ProcessLookupError, OSError):
                    pass
        except Exception as e:
            logger.debug(f"Error checking stale pidfile: {e}")

    try:
        flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
        fd = os.open(pid_file, flags, 0o600)
        with os.fdopen(fd, "w") as fp:
            fp.write(str(os.getpid()))
    except Exception as e:
        logger.warning(f"Could not create PID file: {e}")

def release_pid_lock():
    pid_file = os.path.join(get_runtime_dir(), "bridge.pid")
    if os.path.isfile(pid_file):
        try:
            os.remove(pid_file)
        except Exception:
            pass

# ----------------- D-Bus Helper Functions -----------------
def get_session_bus():
    if not DBUS_AVAILABLE:
        return None
    try:
        return dbus.SessionBus()
    except Exception as e:
        logger.debug(f"Session bus unavailable: {e}")
        return None

def get_system_bus():
    if not DBUS_AVAILABLE:
        return None
    try:
        return dbus.SystemBus()
    except Exception as e:
        logger.debug(f"System bus unavailable: {e}")
        return None

# ----------------- Real System State Operations -----------------
def get_wallpapers():
    if not os.path.isdir(WALLPAPER_DIR):
        return []

    files = []
    # Case-insensitive matching across allowed image formats
    try:
        for entry in os.scandir(WALLPAPER_DIR):
            if entry.is_file():
                ext = os.path.splitext(entry.name)[1].lower()
                if ext in ALLOWED_EXTENSIONS:
                    files.append(entry.path)
    except Exception as e:
        logger.error(f"Failed scanning wallpapers in {WALLPAPER_DIR}: {e}")
        return []

    def sort_key(f):
        base = os.path.splitext(os.path.basename(f))[0]
        return (0, int(base)) if base.isdigit() else (1, base.lower())

    files.sort(key=sort_key)
    return [{
        "name": os.path.splitext(os.path.basename(f))[0],
        "filename": os.path.basename(f),
        "path": f,
        "url": Path(f).as_uri()
    } for f in files]

def get_current_wallpaper():
    try:
        if os.path.isfile(PLASMA_CONFIG):
            with open(PLASMA_CONFIG, "r", encoding="utf-8", errors="ignore") as fp:
                for line in fp:
                    if line.startswith("Image=file://"):
                        raw_uri = line.strip().split("Image=", 1)[1]
                        parsed_path = urllib.parse.unquote(raw_uri.replace("file://", ""))
                        return parsed_path
    except Exception as e:
        logger.debug(f"Could not read current wallpaper from config: {e}")
    return ""

def set_wallpaper_image(image_path):
    # Canonicalize and prevent path traversal / escaping approved directory (BUG-002)
    if not image_path or not isinstance(image_path, str):
        return {"ok": False, "error": "invalid_path_parameter"}, 400

    try:
        allowed_base = os.path.realpath(WALLPAPER_DIR)
        canonical_target = os.path.realpath(os.path.expanduser(image_path))

        # Enforce containment
        common = os.path.commonpath([canonical_target, allowed_base])
        if common != allowed_base or not canonical_target.startswith(allowed_base + os.sep):
            logger.warning(f"Forbidden wallpaper path access attempted: {image_path}")
            return {"ok": False, "error": "path_outside_allowed_directory"}, 403

        # Enforce image extension allowlist
        ext = os.path.splitext(canonical_target)[1].lower()
        if ext not in ALLOWED_EXTENSIONS:
            return {"ok": False, "error": "unsupported_image_extension"}, 400

        # Enforce actual file existence
        if not os.path.isfile(canonical_target):
            return {"ok": False, "error": "file_not_found"}, 404

        if not os.path.isfile(SET_WALLPAPER_SCRIPT):
            # Fallback to direct plasma-apply-wallpaperimage if helper script is absent
            apply_bin = shutil_which = "/usr/bin/plasma-apply-wallpaperimage"
            if os.path.isfile(apply_bin):
                res = subprocess.run([apply_bin, canonical_target], timeout=10, capture_output=True, text=True)
                if res.returncode == 0:
                    return {"ok": True, "path": canonical_target, "method": "plasma-apply-wallpaperimage"}, 200
                else:
                    return {"ok": False, "error": f"plasma_apply_failed: {res.stderr.strip()}"}, 500
            return {"ok": False, "error": "wallpaper_script_unavailable"}, 503

        # Run script with reap and timeout to eliminate zombie processes (BUG-018)
        proc = subprocess.run(
            ["/usr/bin/bash", SET_WALLPAPER_SCRIPT, canonical_target],
            timeout=15,
            capture_output=True,
            text=True
        )
        if proc.returncode == 0:
            logger.info(f"Wallpaper successfully set to {canonical_target}")
            return {"ok": True, "path": canonical_target}, 200
        else:
            logger.error(f"Wallpaper script failed (code {proc.returncode}): {proc.stderr.strip()}")
            return {"ok": False, "error": "script_execution_failed"}, 500

    except subprocess.TimeoutExpired:
        logger.error("Wallpaper application timed out after 15s")
        return {"ok": False, "error": "timeout"}, 504
    except Exception as e:
        logger.exception("Unexpected error in set_wallpaper_image")
        return {"ok": False, "error": "internal_error"}, 500

def toggle_island_tab(tab_index=3):
    sbus = get_session_bus()
    if not sbus:
        return {"ok": False, "error": "session_bus_unavailable"}, 503

    try:
        ps = sbus.get_object("org.kde.plasmashell", "/PlasmaShell")
        iface = dbus.Interface(ps, "org.kde.PlasmaShell")
        script = f"""
        var c = panels().concat(desktops());
        for (var i = 0; i < c.length; i++) {{
            var w = c[i].widgets('io.github.wnibraj.virtualnotch');
            for (var j = 0; j < w.length; j++) {{
                var open = w[j].readConfig('open', 'false');
                var activeTab = w[j].readConfig('activeTab', '0');
                w[j].currentConfigGroup = ['General'];
                if (open === 'true' && activeTab === '{tab_index}') {{
                    w[j].writeConfig('hover', 0);
                    w[j].writeConfig('open', false);
                }} else {{
                    w[j].writeConfig('activeTab', {tab_index});
                    w[j].writeConfig('hover', 3);
                    w[j].writeConfig('open', true);
                }}
                w[j].reloadConfig();
            }}
        }}
        """
        iface.evaluateScript(script)
        return {"ok": True, "tab": tab_index}, 200
    except Exception as e:
        logger.error(f"toggle_island_tab failed: {e}")
        return {"ok": False, "error": "dbus_script_failed"}, 502

def check_docker_status():
    """
    Checks if Docker / Docker Desktop daemon is actually running on this system.
    Returns real status, never fabricated.
    """
    user_home = os.path.expanduser("~")
    socket_candidates = [
        os.path.join(user_home, ".docker/desktop/docker.sock"),
        os.path.join(user_home, ".docker/run/docker.sock"),
        "/var/run/docker.sock"
    ]
    for sock in socket_candidates:
        if os.path.exists(sock):
            try:
                import socket
                s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
                s.settimeout(0.5)
                s.connect(sock)
                s.close()
                is_desktop = "desktop" in sock
                return {
                    "running": True,
                    "type": "desktop" if is_desktop else "daemon",
                    "status": "Docker Desktop Running" if is_desktop else "Docker Running"
                }
            except Exception:
                pass

    try:
        proc = subprocess.run(
            ["pgrep", "-f", "com.docker.backend|dockerd|docker-desktop"],
            capture_output=True,
            timeout=1
        )
        if proc.returncode == 0 and proc.stdout.strip():
            return {"running": True, "type": "process", "status": "Docker Running"}
    except Exception:
        pass

    return {"running": False, "type": None, "status": "Docker Stopped"}

def get_system_state():
    """
    Returns confirmed, non-fabricated system state.
    Missing or uncontactable services explicitly report available: False and None values.
    """
    sbus = get_session_bus()
    sysbus = get_system_bus()

    res = {
        "services_available": {
            "dbus": DBUS_AVAILABLE,
            "power_profiles": False,
            "brightness": False,
            "clipboard": False,
            "network_manager": False,
            "bluetooth": False
        },
        "power_profile": None,
        "brightness_pct": None,
        "clipboard_history": [],
        "wifi_enabled": None,
        "bt_powered": None,
        "docker": check_docker_status(),
        "current_wallpaper": get_current_wallpaper()
    }

    # 1. Power Profile (tuned-ppd or power-profiles-daemon via system bus)
    if sysbus:
        try:
            pp = sysbus.get_object("net.hadess.PowerProfiles", "/net/hadess/PowerProfiles")
            props = dbus.Interface(pp, "org.freedesktop.DBus.Properties")
            profile = str(props.Get("net.hadess.PowerProfiles", "ActiveProfile"))
            res["power_profile"] = profile
            res["services_available"]["power_profiles"] = True
        except Exception as e:
            logger.debug(f"PowerProfiles query: {e}")

    # 2. Brightness (Solid PowerManagement via session bus)
    if sbus:
        try:
            solid = sbus.get_object("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl")
            b_iface = dbus.Interface(solid, "org.kde.Solid.PowerManagement.Actions.BrightnessControl")
            cur = int(b_iface.brightness())
            mx = int(b_iface.brightnessMax())
            if mx > 0:
                res["brightness_pct"] = int(round((cur / mx) * 100))
                res["services_available"]["brightness"] = True
        except Exception as e:
            logger.debug(f"Brightness query: {e}")

    # 3. Klipper History
    if sbus:
        try:
            klipper = sbus.get_object("org.kde.klipper", "/klipper")
            k_iface = dbus.Interface(klipper, "org.kde.klipper.klipper")
            hist = [str(item) for item in k_iface.getClipboardHistoryMenu()[:15]]
            res["clipboard_history"] = hist
            res["services_available"]["clipboard"] = True
        except Exception as e:
            logger.debug(f"Klipper query: {e}")

    # 4. NetworkManager Wi-Fi Status
    if sysbus:
        try:
            nm = sysbus.get_object("org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager")
            props = dbus.Interface(nm, "org.freedesktop.DBus.Properties")
            res["wifi_enabled"] = bool(props.Get("org.freedesktop.NetworkManager", "WirelessEnabled"))
            res["services_available"]["network_manager"] = True
        except Exception as e:
            logger.debug(f"NetworkManager query: {e}")

    # 5. BlueZ Status across all available adapters
    if sysbus:
        try:
            manager = sysbus.get_object("org.bluez", "/")
            om = dbus.Interface(manager, "org.freedesktop.DBus.ObjectManager")
            objects = om.GetManagedObjects()
            for path, interfaces in objects.items():
                if "org.bluez.Adapter1" in interfaces:
                    res["bt_powered"] = bool(interfaces["org.bluez.Adapter1"].get("Powered", False))
                    res["services_available"]["bluetooth"] = True
                    break
        except Exception as e:
            logger.debug(f"BlueZ query: {e}")

    return res, 200

def set_system_power_profile(profile):
    if profile not in ("power-saver", "balanced", "performance"):
        return {"ok": False, "error": "invalid_profile_name"}, 400

    sysbus = get_system_bus()
    if not sysbus:
        return {"ok": False, "error": "system_bus_unavailable"}, 503

    try:
        pp = sysbus.get_object("net.hadess.PowerProfiles", "/net/hadess/PowerProfiles")
        props = dbus.Interface(pp, "org.freedesktop.DBus.Properties")
        props.Set("net.hadess.PowerProfiles", "ActiveProfile", str(profile))
        logger.info(f"Power profile successfully set to {profile}")
        return {"ok": True, "power_profile": profile}, 200
    except Exception as e:
        logger.error(f"Failed setting power profile to {profile}: {e}")
        return {"ok": False, "error": "failed_setting_profile"}, 502

def set_system_brightness(pct):
    if not isinstance(pct, int) or not (0 <= pct <= 100):
        return {"ok": False, "error": "pct_must_be_integer_0_100"}, 400

    sbus = get_session_bus()
    if not sbus:
        return {"ok": False, "error": "session_bus_unavailable"}, 503

    try:
        solid = sbus.get_object("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement/Actions/BrightnessControl")
        b_iface = dbus.Interface(solid, "org.kde.Solid.PowerManagement.Actions.BrightnessControl")
        mx = int(b_iface.brightnessMax())
        val = int(round((max(1, pct) / 100.0) * mx))
        b_iface.setBrightness(val)
        logger.info(f"Display brightness set to {pct}% (value {val}/{mx})")
        return {"ok": True, "brightness_pct": pct}, 200
    except Exception as e:
        logger.error(f"Failed setting brightness to {pct}: {e}")
        return {"ok": False, "error": "failed_setting_brightness"}, 502

def copy_to_clipboard(text):
    if not isinstance(text, str):
        return {"ok": False, "error": "text_must_be_string"}, 400

    sbus = get_session_bus()
    if not sbus:
        return {"ok": False, "error": "session_bus_unavailable"}, 503

    try:
        klipper = sbus.get_object("org.kde.klipper", "/klipper")
        k_iface = dbus.Interface(klipper, "org.kde.klipper.klipper")
        k_iface.setClipboardContents(text)
        return {"ok": True, "length": len(text)}, 200
    except Exception as e:
        logger.error(f"Failed copying to clipboard: {e}")
        return {"ok": False, "error": "klipper_error"}, 502

def clear_system_clipboard():
    sbus = get_session_bus()
    if not sbus:
        return {"ok": False, "error": "session_bus_unavailable"}, 503

    try:
        klipper = sbus.get_object("org.kde.klipper", "/klipper")
        k_iface = dbus.Interface(klipper, "org.kde.klipper.klipper")
        k_iface.clearClipboardHistory()
        logger.info("Clipboard history cleared via Klipper")
        return {"ok": True}, 200
    except Exception as e:
        logger.error(f"Failed clearing clipboard history: {e}")
        return {"ok": False, "error": "klipper_error"}, 502

# ----------------- HTTP Server Handler -----------------
class ThreadedHTTPServer(ThreadingMixIn, HTTPServer):
    daemon_threads = True
    allow_reuse_address = True

class HardenedBridgeHandler(BaseHTTPRequestHandler):
    server_version = "VirtualNotchBridge/2.0"

    def _send_json(self, status_code, data):
        body = json.dumps(data).encode("utf-8")
        self.send_response(status_code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        # Strictly NO Access-Control-Allow-Origin headers!
        self.end_headers()
        self.wfile.write(body)

    def _validate_request(self):
        """
        Validates Host, Origin, and Session Authentication Token.
        Returns True if authorized, False otherwise (sends response).
        """
        # 1. Validate Host against DNS rebinding
        host = self.headers.get("Host", "").lower()
        server_port = self.server.server_address[1]
        valid_hosts = (
            f"127.0.0.1:{server_port}",
            f"localhost:{server_port}",
            "127.0.0.1",
            "localhost"
        )
        if host not in valid_hosts:
            logger.warning(f"Rejected request with invalid Host: {host}")
            self._send_json(403, {"error": "forbidden_host"})
            return False

        # 2. Validate Origin (block all browser cross-origin requests)
        origin = self.headers.get("Origin")
        if origin and origin != "null" and not (origin.startswith("http://127.0.0.1") or origin.startswith("http://localhost")):
            logger.warning(f"Rejected cross-origin browser request from Origin: {origin}")
            self._send_json(403, {"error": "forbidden_origin"})
            return False

        # Health endpoint is public on loopback
        if self.path == "/api/health":
            return True

        # Local QML client token handshake (strictly blocks browser clients via CORS + header gating)
        if self.path == "/api/auth/token":
            origin = self.headers.get("Origin")
            referer = self.headers.get("Referer")
            sec_site = self.headers.get("Sec-Fetch-Site")
            sec_mode = self.headers.get("Sec-Fetch-Mode")
            client_id = self.headers.get("X-VirtualNotch-Client")
            if origin or referer or sec_site or sec_mode or client_id != "Plasma-DynamicIsland":
                logger.warning(f"Rejected token handshake from unauthorized client (Origin={origin}, Sec-Fetch={sec_site}, Client={client_id})")
                self._send_json(403, {"error": "forbidden_client"})
                return False
            return True

        # 3. Validate Token
        token = self.headers.get("X-VirtualNotch-Token")
        if not token:
            auth_header = self.headers.get("Authorization", "")
            if auth_header.startswith("Bearer "):
                token = auth_header[7:].strip()

        if not token or not secrets.compare_digest(token, SESSION_TOKEN):
            logger.warning("Rejected unauthenticated request missing valid X-VirtualNotch-Token")
            self._send_json(401, {"error": "unauthorized"})
            return False

        return True

    def do_OPTIONS(self):
        # Reject all CORS preflight requests
        self.send_response(405)
        self.end_headers()

    def do_GET(self):
        try:
            if not self._validate_request():
                return

            if self.path == "/api/health":
                self._send_json(200, {
                    "status": "healthy",
                    "version": "2.0.0",
                    "dbus_available": DBUS_AVAILABLE
                })
            elif self.path == "/api/auth/token":
                self._send_json(200, {"token": SESSION_TOKEN})
            elif self.path == "/api/state":
                data, code = get_system_state()
                self._send_json(code, data)
            elif self.path == "/api/wallpapers":
                data = {
                    "wallpapers": get_wallpapers(),
                    "current_wallpaper": get_current_wallpaper()
                }
                self._send_json(200, data)
            elif self.path.startswith("/api/set_") or self.path == "/api/clear_clipboard" or self.path == "/api/toggle_island":
                # Reject state-changing calls via GET (BUG-003)
                self._send_json(405, {"error": "method_not_allowed", "message": "State-changing actions require POST"})
            else:
                self._send_json(404, {"error": "not_found"})
        except Exception:
            logger.exception("Unexpected exception in do_GET")
            self._send_json(500, {"error": "internal_server_error"})

    def do_POST(self):
        try:
            if not self._validate_request():
                return

            # Validate Content-Type
            ct = self.headers.get("Content-Type", "").lower()
            if "application/json" not in ct:
                self._send_json(415, {"error": "unsupported_media_type", "expected": "application/json"})
                return

            # Validate and cap Content-Length (BUG-004, BUG-005)
            cl_header = self.headers.get("Content-Length")
            if not cl_header:
                self._send_json(400, {"error": "missing_content_length"})
                return

            try:
                content_length = int(cl_header)
            except ValueError:
                self._send_json(400, {"error": "invalid_content_length"})
                return

            if content_length < 0 or content_length > MAX_BODY_BYTES:
                self._send_json(413, {"error": "payload_too_large", "max_bytes": MAX_BODY_BYTES})
                return

            # Read and parse body safely
            body = self.rfile.read(content_length) if content_length > 0 else b"{}"
            try:
                req_data = json.loads(body.decode("utf-8")) if body else {}
            except Exception:
                self._send_json(400, {"error": "malformed_json"})
                return

            if not isinstance(req_data, dict):
                self._send_json(400, {"error": "payload_must_be_json_object"})
                return

            # Route dispatcher (BUG-003)
            if self.path == "/api/set_wallpaper":
                path = req_data.get("path")
                if not path or not isinstance(path, str):
                    self._send_json(400, {"error": "missing_or_invalid_path"})
                    return
                data, code = set_wallpaper_image(path)
                self._send_json(code, data)

            elif self.path == "/api/set_brightness":
                pct = req_data.get("pct")
                if pct is None:
                    self._send_json(400, {"error": "missing_pct"})
                    return
                try:
                    pct_int = int(pct)
                except (ValueError, TypeError):
                    self._send_json(400, {"error": "pct_must_be_integer"})
                    return
                data, code = set_system_brightness(pct_int)
                self._send_json(code, data)

            elif self.path == "/api/set_power_profile":
                profile = req_data.get("profile")
                if not profile or not isinstance(profile, str):
                    self._send_json(400, {"error": "missing_or_invalid_profile"})
                    return
                data, code = set_system_power_profile(profile)
                self._send_json(code, data)

            elif self.path == "/api/copy_clipboard":
                text = req_data.get("text")
                if text is None or not isinstance(text, str):
                    self._send_json(400, {"error": "missing_or_invalid_text"})
                    return
                data, code = copy_to_clipboard(text)
                self._send_json(code, data)

            elif self.path == "/api/clear_clipboard":
                data, code = clear_system_clipboard()
                self._send_json(code, data)

            elif self.path == "/api/toggle_island":
                tab = req_data.get("tab", 3)
                try:
                    tab_int = int(tab)
                except (ValueError, TypeError):
                    self._send_json(400, {"error": "tab_must_be_integer"})
                    return
                data, code = toggle_island_tab(tab_int)
                self._send_json(code, data)

            elif self.path in ("/api/state", "/api/wallpapers", "/api/health"):
                self._send_json(405, {"error": "method_not_allowed", "message": "Read-only endpoints require GET"})

            else:
                self._send_json(404, {"error": "not_found"})

        except Exception:
            logger.exception("Unexpected exception in do_POST")
            self._send_json(500, {"error": "internal_server_error"})

    def log_message(self, format, *args):
        # Route access logs to structured logger at DEBUG level
        logger.debug(f"{self.address_string()} - {format % args}")

# ----------------- Daemon Lifecycle -----------------
def run_server(port=DEFAULT_PORT):
    acquire_pid_lock()
    server = ThreadedHTTPServer(("127.0.0.1", port), HardenedBridgeHandler)

    def shutdown_signal_handler(signum, frame):
        logger.info(f"Received termination signal ({signum}). Shutting down gracefully...")
        release_pid_lock()
        try:
            server.server_close()
        except Exception:
            pass
        os._exit(0)

    signal.signal(signal.SIGTERM, shutdown_signal_handler)
    signal.signal(signal.SIGINT, shutdown_signal_handler)

    logger.info(f"Virtual Notch Control Bridge listening securely on http://127.0.0.1:{port}")
    try:
        server.serve_forever()
    finally:
        release_pid_lock()
        server.server_close()

if __name__ == "__main__":
    if "--daemon" in sys.argv or len(sys.argv) == 1:
        run_server()
    elif len(sys.argv) > 1 and sys.argv[1] == "--health":
        print(json.dumps({"status": "installed", "version": "2.0.0"}))
    else:
        print("Usage: control_bridge.py [--daemon | --health]")
