#!/usr/bin/env bash
# Self-healing SMB media mount script for apollo.
# Install to /usr/local/libexec/apollo-mount-media.sh (root:wheel, 0755)
# and invoke via /Library/LaunchDaemons/com.apollo.mount-media.plist.
#
# Drops privileges strictly for mount_smbfs so the SMB share is always mounted
# by `apollo` (avoiding macOS autofs/smbfs single-UID lockouts when root touches
# the mount point first).
set -euo pipefail

ENV_FILE="${APOLLO_SMB_ENV:-/etc/apollo-smb.env}"

log() {
  printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run as root (invoked by com.apollo.mount-media LaunchDaemon)" >&2
  exit 1
fi

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "ERROR: Missing SMB env file: ${ENV_FILE}" >&2
  exit 1
fi

# shellcheck source=/dev/null
source "${ENV_FILE}"

: "${SMB_USER:?SMB_USER missing in ${ENV_FILE}}"
: "${SMB_PASS_ENCODED:?SMB_PASS_ENCODED missing in ${ENV_FILE}}"
: "${SMB_HOST:?SMB_HOST missing in ${ENV_FILE}}"
: "${SMB_SHARE:?SMB_SHARE missing in ${ENV_FILE}}"
: "${MOUNT_POINT:?MOUNT_POINT missing in ${ENV_FILE}}"
: "${MOUNT_USER:?MOUNT_USER missing in ${ENV_FILE}}"

# Fast-path health check: already mounted read-only as MOUNT_USER and readable.
MOUNT_LINE="$(/sbin/mount | grep -F " on ${MOUNT_POINT} (smbfs," || true)"
if [[ -n "${MOUNT_LINE}" ]] \
   && [[ "${MOUNT_LINE}" == *"mounted by ${MOUNT_USER}"* ]] \
   && /usr/bin/sudo -n -u "${MOUNT_USER}" /bin/ls "${MOUNT_POINT}" >/dev/null 2>&1; then
  exit 0
fi

# Unmount any stale or wrong-owner mount at MOUNT_POINT.
if /sbin/mount | grep -F -q " on ${MOUNT_POINT} ("; then
  log "Unmounting stale or wrong-owner mount at ${MOUNT_POINT}"
  /sbin/umount -f "${MOUNT_POINT}" 2>/dev/null \
    || /usr/sbin/diskutil unmount force "${MOUNT_POINT}" 2>/dev/null \
    || true
fi

# Ensure mountpoint exists and is owned by MOUNT_USER so unprivileged mount succeeds.
/bin/mkdir -p "${MOUNT_POINT}"
/usr/sbin/chown "${MOUNT_USER}:staff" "${MOUNT_POINT}"
/bin/chmod 0755 "${MOUNT_POINT}"

# Wait up to 15s for SMB port 445 (helps during early boot network bring-up).
READY=0
for _ in $(seq 1 15); do
  if /usr/bin/nc -z -w 2 "${SMB_HOST}" 445 >/dev/null 2>&1; then
    READY=1
    break
  fi
  sleep 1
done

if [[ "${READY}" -ne 1 ]]; then
  log "ERROR: ${SMB_HOST}:445 unreachable after 15s; will retry on next interval"
  exit 1
fi

log "Mounting //${SMB_USER}@${SMB_HOST}/${SMB_SHARE} read-only at ${MOUNT_POINT} as ${MOUNT_USER}"
/usr/bin/sudo -n -u "${MOUNT_USER}" /sbin/mount_smbfs \
  -o soft,rdonly,nodev,nosuid,nopassprompt,nobrowse,filemode=0444,dirmode=0555 \
  "//${SMB_USER}:${SMB_PASS_ENCODED}@${SMB_HOST}/${SMB_SHARE}" \
  "${MOUNT_POINT}"

/usr/bin/sudo -n -u "${MOUNT_USER}" /bin/ls "${MOUNT_POINT}" >/dev/null
log "Mounted ${MOUNT_POINT} read-only as ${MOUNT_USER} (verified readable)"
