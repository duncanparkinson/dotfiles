#!/bin/bash
set -euo pipefail

label="io.drrp.tailnet-demo"
source_plist="$(cd "$(dirname "$0")" && pwd)/${label}.plist"
agent="${HOME}/Library/LaunchAgents/${label}.plist"
tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"

if [[ "${1:-}" != "remove" ]]; then
  host="$("${tailscale}" status --json | plutil -extract Self.DNSName raw -o - -)"
  host="${host%.}"
  node="$(command -v node)"
  [[ -n "${host}" && -x "${node}" ]]
fi

launchctl bootout "gui/$(id -u)/${label}" 2>/dev/null || true
if [[ "${1:-}" == "remove" ]]; then
  rm -f "${agent}"
  "${tailscale}" serve --tls-terminated-tcp=443 off
  "${tailscale}" serve --tls-terminated-tcp=8444 off
  exit 0
fi

cp "${source_plist}" "${agent}"
/usr/libexec/PlistBuddy \
  -c "Set :EnvironmentVariables:TAILNET_DEMO_HOST ${host}" \
  -c "Set :ProgramArguments:0 ${node}" "${agent}"
for _ in 1 2 3 4 5; do
  launchctl bootstrap "gui/$(id -u)" "${agent}" 2>/dev/null && break
  sleep 1
done
launchctl print "gui/$(id -u)/${label}" >/dev/null
"${tailscale}" serve --https=443 off 2>/dev/null || true
"${tailscale}" serve --https=8444 off 2>/dev/null || true
"${tailscale}" serve --bg --tls-terminated-tcp=443 tcp://127.0.0.1:7710
"${tailscale}" serve --bg --tls-terminated-tcp=8444 tcp://127.0.0.1:7711
