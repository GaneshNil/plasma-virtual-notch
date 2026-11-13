#!/usr/bin/env python3
"""
Unit and Integration Tests for Virtual Notch Control Bridge Security
Tests all security constraints: BUG-001 through BUG-007
"""

import sys
import os
import json
import time
import socket
import urllib.request
import urllib.error
import threading
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))
import control_bridge

TEST_PORT = 29842

class TestBridgeSecurity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Start bridge on TEST_PORT in background thread
        cls.server = control_bridge.ThreadedHTTPServer(("127.0.0.1", TEST_PORT), control_bridge.HardenedBridgeHandler)
        cls.server_thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.server_thread.start()
        cls.token = control_bridge.SESSION_TOKEN
        time.sleep(0.1)

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def _request(self, method, path, data=None, headers=None):
        url = f"http://127.0.0.1:{TEST_PORT}{path}"
        req_headers = {"Host": f"127.0.0.1:{TEST_PORT}"}
        if headers:
            req_headers.update(headers)

        body = None
        if data is not None:
            if isinstance(data, (dict, list)):
                body = json.dumps(data).encode("utf-8")
                if "Content-Type" not in req_headers:
                    req_headers["Content-Type"] = "application/json"
            elif isinstance(data, str):
                body = data.encode("utf-8")
            elif isinstance(data, bytes):
                body = data

        req = urllib.request.Request(url, data=body, headers=req_headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=3) as resp:
                status = resp.status
                resp_headers = dict(resp.headers)
                resp_body = resp.read().decode("utf-8")
                return status, resp_headers, resp_body
        except urllib.error.HTTPError as e:
            resp_headers = dict(e.headers)
            resp_body = e.read().decode("utf-8")
            return e.code, resp_headers, resp_body

    def test_health_check_public(self):
        """Public health check returns 200 without token"""
        status, headers, body = self._request("GET", "/api/health")
        self.assertEqual(status, 200)
        data = json.loads(body)
        self.assertEqual(data.get("status"), "healthy")

    def test_no_cors_headers_and_options_rejected(self):
        """CORS headers must be absent and OPTIONS returns 405 (BUG-001)"""
        status, headers, _ = self._request("OPTIONS", "/api/state")
        self.assertEqual(status, 405)
        self.assertNotIn("access-control-allow-origin", [k.lower() for k in headers.keys()])

    def test_unauthenticated_request_blocked(self):
        """Requests without token must return 401 Unauthorized (BUG-001)"""
        status, _, body = self._request("GET", "/api/state")
        self.assertEqual(status, 401)
        data = json.loads(body)
        self.assertEqual(data.get("error"), "unauthorized")

    def test_authenticated_state_request(self):
        """Requests with valid X-VirtualNotch-Token succeed (BUG-001)"""
        status, _, body = self._request("GET", "/api/state", headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 200)
        data = json.loads(body)
        self.assertIn("services_available", data)

    def test_foreign_origin_blocked(self):
        """Browser cross-origin requests with foreign Origin header return 403 (BUG-001)"""
        status, _, _ = self._request("GET", "/api/health", headers={"Origin": "https://attacker.example.com"})
        self.assertEqual(status, 403)

    def test_auth_token_handshake_and_browser_blocking(self):
        """QML loopback client gets token, but browser clients with Origin/UA/Sec-Fetch are blocked (BUG-001)"""
        # Authorized QML client gets token
        status, _, body = self._request("GET", "/api/auth/token", headers={"X-VirtualNotch-Client": "Plasma-DynamicIsland"})
        self.assertEqual(status, 200)
        data = json.loads(body)
        self.assertEqual(data.get("token"), self.token)

        # Client missing custom header is blocked
        status, _, _ = self._request("GET", "/api/auth/token")
        self.assertEqual(status, 403)

        # Browser client with Origin is blocked
        status, _, _ = self._request("GET", "/api/auth/token", headers={"Origin": "https://attacker.example.com", "X-VirtualNotch-Client": "Plasma-DynamicIsland"})
        self.assertEqual(status, 403)

        # Browser client with Sec-Fetch-Site is blocked
        status, _, _ = self._request("GET", "/api/auth/token", headers={"Sec-Fetch-Site": "cross-site", "X-VirtualNotch-Client": "Plasma-DynamicIsland"})
        self.assertEqual(status, 403)

    def test_invalid_host_header_blocked(self):
        """DNS rebinding via unexpected Host header returns 403 (BUG-001)"""
        status, _, _ = self._request("GET", "/api/health", headers={"Host": "attacker.example.com"})
        self.assertEqual(status, 403)

    def test_state_changing_get_rejected(self):
        """State-changing routes via GET return 405 Method Not Allowed (BUG-003)"""
        status, _, _ = self._request("GET", "/api/set_brightness", headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 405)

    def test_unknown_route_returns_404(self):
        """Unmapped routes return 404 (BUG-003)"""
        status, _, _ = self._request("POST", "/api/nonexistent_action", data={"x": 1}, headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 404)

    def test_directory_traversal_path_blocked(self):
        """Directory traversal in wallpaper path returns 403 (BUG-002)"""
        status, _, body = self._request("POST", "/api/set_wallpaper", data={"path": "../../../etc/passwd"}, headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 403)
        data = json.loads(body)
        self.assertEqual(data.get("error"), "path_outside_allowed_directory")

    def test_non_image_extension_blocked(self):
        """Non-image extension in wallpaper path returns 400 (BUG-002)"""
        safe_non_image = os.path.join(control_bridge.WALLPAPER_DIR, "malicious.sh")
        status, _, body = self._request("POST", "/api/set_wallpaper", data={"path": safe_non_image}, headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 400)
        data = json.loads(body)
        self.assertEqual(data.get("error"), "unsupported_image_extension")

    def test_malformed_json_returns_400(self):
        """Malformed JSON returns 400 Bad Request (BUG-006)"""
        status, _, body = self._request("POST", "/api/set_brightness", data="{invalid_json}", headers={"X-VirtualNotch-Token": self.token, "Content-Type": "application/json"})
        self.assertEqual(status, 400)
        data = json.loads(body)
        self.assertEqual(data.get("error"), "malformed_json")

    def test_non_numeric_parameters_return_400(self):
        """Non-numeric parameters return 400 Bad Request (BUG-004)"""
        status, _, body = self._request("POST", "/api/set_brightness", data={"pct": "abc"}, headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 400)
        data = json.loads(body)
        self.assertEqual(data.get("error"), "pct_must_be_integer")

    def test_oversized_payload_returns_413(self):
        """Payload exceeding 16 KiB returns 413 Payload Too Large (BUG-005)"""
        oversized = {"text": "A" * (20 * 1024)}
        status, _, body = self._request("POST", "/api/copy_clipboard", data=oversized, headers={"X-VirtualNotch-Token": self.token})
        self.assertEqual(status, 413)

if __name__ == "__main__":
    unittest.main()
