#!/usr/bin/env bash
# Headless Plex Media Server claim helper for apollo (reusable on fresh installs).
# Usage: sudo ./hosts/apollo/scripts/claim-plex.sh
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

SERVICE_USER="${SERVICE_USER:-apollo}"
FRIENDLY_NAME="${PLEX_FRIENDLY_NAME:-apollo}"

if [[ -z "${CLAIM_TOKEN:-}" ]]; then
  printf 'Paste Plex claim token from https://plex.tv/claim (claim-...): '
  read -r -s CLAIM_TOKEN
  echo
fi

CLIENT_ID="$(sudo -u "${SERVICE_USER}" defaults read com.plexapp.plexmediaserver ProcessedMachineIdentifier)"
RESP="$(curl -fsS -X POST \
  -H "X-Plex-Client-Identifier: ${CLIENT_ID}" \
  -H "X-Plex-Product: Plex Media Server" \
  -H "X-Plex-Platform: macOS" \
  "https://plex.tv/api/claim/exchange?token=${CLAIM_TOKEN}")"
unset CLAIM_TOKEN

eval "$(RESP="$RESP" /usr/bin/python3 - <<'PY'
import os
import shlex
import xml.etree.ElementTree as ET

root = ET.fromstring(os.environ["RESP"])
tok = (
    root.findtext("authentication-token")
    or root.attrib.get("authToken")
    or root.attrib.get("authenticationToken")
    or ""
)
usr = root.findtext("username") or root.attrib.get("username") or ""
mail = root.findtext("email") or root.attrib.get("email") or ""
if not tok:
    raise SystemExit("Failed to extract PlexOnlineToken from plex.tv response")

print(f"PLEX_TOKEN={shlex.quote(tok)}")
print(f"PLEX_USER={shlex.quote(usr)}")
print(f"PLEX_MAIL={shlex.quote(mail)}")
PY
)"
unset RESP

echo "==> Stopping com.apollo.plex"
launchctl bootout system/com.apollo.plex 2>/dev/null || true
for _ in $(seq 1 15); do
  if ! launchctl print system/com.apollo.plex >/dev/null 2>&1; then
    break
  fi
  sleep 1
done
sleep 1

echo "==> Writing Plex credentials for ${SERVICE_USER}"
sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver PlexOnlineToken -string "${PLEX_TOKEN}"
[[ -n "${PLEX_USER}" ]] && sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver PlexOnlineUsername -string "${PLEX_USER}"
[[ -n "${PLEX_MAIL}" ]] && sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver PlexOnlineMail -string "${PLEX_MAIL}"
sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver AcceptedEULA -bool true
sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver PublishServerOnPlexOnlineKey -bool true
sudo -u "${SERVICE_USER}" defaults write com.plexapp.plexmediaserver FriendlyName -string "${FRIENDLY_NAME}"
unset PLEX_TOKEN PLEX_USER PLEX_MAIL

echo "==> Starting com.apollo.plex"
launchctl bootstrap system /Library/LaunchDaemons/com.apollo.plex.plist
sleep 4
curl -s http://127.0.0.1:32400/identity
echo
