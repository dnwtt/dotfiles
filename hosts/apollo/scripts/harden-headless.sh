#!/usr/bin/env bash
# Idempotent macOS headless server hardening for apollo (run as admin via sudo).
# Reusable when bootstrapping a new Mac mini (e.g., M6 32 GB).
#
# Usage:
#   sudo ./hosts/apollo/scripts/harden-headless.sh
#   sudo XCODE_MAX_COMPILE_TASKS=8 ./hosts/apollo/scripts/harden-headless.sh   # for 32 GB M6
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

SERVICE_USER="${SERVICE_USER:-apollo}"
XCODE_MAX_COMPILE_TASKS="${XCODE_MAX_COMPILE_TASKS:-4}"

echo "==> Configuring power management (always-on headless server)"
pmset -a \
  sleep 0 \
  disksleep 0 \
  displaysleep 1 \
  hibernatemode 0 \
  powernap 0 \
  autorestart 1 \
  womp 1

echo "==> Disabling Spotlight indexing (erase index BEFORE disabling so state persists)"
mdutil -X /System/Volumes/Data || true
mdutil -a -i off || true
mdutil -a -d || true
mdutil -i off /System/Volumes/Data || true
mdutil -i off /System/Volumes/Preboot || true

if id "${SERVICE_USER}" >/dev/null 2>&1; then
  echo "==> Quieting corespotlightd categories for ${SERVICE_USER}"
  sudo -u "${SERVICE_USER}" defaults write com.apple.Spotlight orderedItems -array \
    '{"enabled" = 0;"name" = "APPLICATIONS";}' \
    '{"enabled" = 0;"name" = "SYSTEM_PREFS";}' \
    '{"enabled" = 0;"name" = "DIRECTORIES";}' \
    '{"enabled" = 0;"name" = "PDF";}' \
    '{"enabled" = 0;"name" = "FONTS";}' \
    '{"enabled" = 0;"name" = "DOCUMENTS";}' \
    '{"enabled" = 0;"name" = "MESSAGES";}' \
    '{"enabled" = 0;"name" = "CONTACT";}' \
    '{"enabled" = 0;"name" = "EVENT_TODO";}' \
    '{"enabled" = 0;"name" = "IMAGES";}' \
    '{"enabled" = 0;"name" = "BOOKMARKS";}' \
    '{"enabled" = 0;"name" = "MUSIC";}' \
    '{"enabled" = 0;"name" = "MOVIES";}' \
    '{"enabled" = 0;"name" = "PRESENTATIONS";}' \
    '{"enabled" = 0;"name" = "SPREADSHEETS";}' \
    '{"enabled" = 0;"name" = "SOURCE";}'

  echo "==> Setting Xcode max concurrent compile tasks=${XCODE_MAX_COMPILE_TASKS} for ${SERVICE_USER}"
  sudo -u "${SERVICE_USER}" defaults write com.apple.dt.Xcode \
    IDEBuildOperationMaxNumberOfConcurrentCompileTasks -int "${XCODE_MAX_COMPILE_TASKS}"
fi

echo "==> Verification"
pmset -g
mdutil -sa
