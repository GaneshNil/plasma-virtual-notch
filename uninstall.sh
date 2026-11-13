#!/usr/bin/env bash
# Removes Virtual Notch (widget + KWin helper + background service) for current user.
set -uo pipefail

ID="io.github.wnibraj.virtualnotch"
KWIN_ID="virtualnotch"
say() { printf '\033[1;35m==>\033[0m %s\n' "$*"; }

say "Stopping and disabling background bridge service"
systemctl --user stop virtualnotch-bridge.service 2>/dev/null || true
systemctl --user disable virtualnotch-bridge.service 2>/dev/null || true
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/virtualnotch-bridge.service"
systemctl --user daemon-reload 2>/dev/null || true

say "Removing the notch from your panels"
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s \
  "var cs=panels().concat(desktops());for(var i=0;i<cs.length;i++){var w=cs[i].widgets('$ID');for(var j=0;j<w.length;j++)w[j].remove();}" \
  >/dev/null 2>&1 || true

say "Stopping the KWin hover helper"
busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$KWIN_ID" >/dev/null 2>&1 || true
kwriteconfig6 --file kwinrc --group Plugins --key "${KWIN_ID}Enabled" --delete 2>/dev/null || true
busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 || true

say "Uninstalling packages"
kpackagetool6 -t Plasma/Applet -r "$ID" 2>&1 || true
kpackagetool6 -t KWin/Script -r "$KWIN_ID" 2>&1 || true

say "Cleaning up local runtime session files"
rm -rf "${XDG_RUNTIME_DIR:-/tmp}/virtualnotch" "/tmp/virtualnotch-$(id -u)" 2>/dev/null || true
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/virtualnotch" 2>/dev/null || true

say "Virtual Notch completely removed."
