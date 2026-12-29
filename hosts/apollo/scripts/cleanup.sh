#!/usr/bin/env sh
# Weekly maintenance script executed as `apollo` by com.apollo.cleanup.plist.
set -eu

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

log "Starting weekly apollo cleanup"

# 1. Prune Xcode DerivedData entries older than 7 days
DERIVED_DATA="${HOME}/Library/Developer/Xcode/DerivedData"
if [ -d "$DERIVED_DATA" ]; then
  log "Pruning DerivedData older than 7 days in $DERIVED_DATA"
  find "$DERIVED_DATA" -mindepth 1 -maxdepth 1 -mtime +7 -exec rm -rf {} + || true
fi

# 2. Reap orphaned simulators only when no xcodebuild is active
if command -v xcrun >/dev/null 2>&1; then
  if ! pgrep -x xcodebuild >/dev/null 2>&1; then
    log "Shutting down idle iOS Simulators"
    xcrun simctl shutdown all 2>/dev/null || true
  else
    log "Skipping simctl shutdown (xcodebuild is running)"
  fi
  log "Deleting unavailable iOS Simulator devices"
  xcrun simctl delete unavailable 2>/dev/null || true
fi

# 3. Garbage-collect Multica daemon workspaces and build caches
if command -v multica >/dev/null 2>&1; then
  log "Running multica daemon gc"
  multica daemon gc || true
fi

log "Disk usage after cleanup:"
df -h /
log "Weekly apollo cleanup complete"
