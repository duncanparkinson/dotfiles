#!/bin/bash
set -euo pipefail

if [[ "$(hostname -s)" != [Nn]oco ]]; then
  echo "tailnet-demo runs on noco only" >&2
  exit 1
fi

label="io.drrp.tailnet-demo"
source_plist="$(cd "$(dirname "$0")" && pwd)/${label}.plist"
agent="${HOME}/Library/LaunchAgents/${label}.plist"
tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"

launchctl bootout "gui/$(id -u)/${label}" 2>/dev/null || true
if [[ "${1:-}" == "remove" ]]; then
  rm -f "${agent}"
  "${tailscale}" serve --https=443 off
  "${tailscale}" serve --https=8444 off
  exit 0
fi

cp "${source_plist}" "${agent}"
for _ in 1 2 3 4 5; do
  launchctl bootstrap "gui/$(id -u)" "${agent}" 2>/dev/null && break
  sleep 1
done
launchctl print "gui/$(id -u)/${label}" >/dev/null
"${tailscale}" serve --bg --https=443 http://127.0.0.1:7710
"${tailscale}" serve --bg --https=8444 http://127.0.0.1:7711
