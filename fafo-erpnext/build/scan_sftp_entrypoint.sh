#!/bin/sh
# SPDX-License-Identifier: MIT
# fafo-erpnext 15.2.0 — the scanner's drop box, run as this app's `scan-sftp` service (same image as `server`).
# An SFTP server that can do ONE thing: let the office scanner write files into the scan inbox that ERPNext
# (erpnext_mcp scan_inbox, v0.464.0+) sweeps every minute. docs/contracts/scan_inbox_v1.md in erpnext_mcp.
#
#   /srv/inbox  = ${APP_DATA_DIR}/sites/scan_inbox   (files land as uid 1000 = frappe, so ERPNext can take them)
#   /keys       = ${APP_DATA_DIR}/scan-sftp          (host keys + the password HASH; never the password)
#
# First start (no /keys/scanner.hash): a new 20-character password is made, its hash kept, and the password written
# ONCE to /keys/NEW-SCANNER-PASSWORD.txt (root only). Read it, type it into the scanner, delete the file.
# New password later: delete /keys/scanner.hash and restart the app.
# This replaces erpnext_mcp's scripts/scan_sftp/install.sh (same file names in /keys, so its state moves over as is).
set -eu
K=/keys
mkdir -p "$K" /srv/inbox /run/sshd
chmod 700 "$K"
chown root:root /srv && chmod 755 /srv
chown 1000:1000 /srv/inbox && chmod 2770 /srv/inbox

[ -f "$K/ssh_host_ed25519_key" ] || ssh-keygen -q -t ed25519 -N '' -C scan-sftp -f "$K/ssh_host_ed25519_key"
[ -f "$K/ssh_host_ecdsa_key" ] || ssh-keygen -q -t ecdsa -b 256 -N '' -C scan-sftp -f "$K/ssh_host_ecdsa_key"
[ -f "$K/ssh_host_rsa_key" ] || ssh-keygen -q -t rsa -b 3072 -N '' -C scan-sftp -f "$K/ssh_host_rsa_key"
touch "$K/authorized_keys"
chmod 600 "$K/authorized_keys" "$K"/ssh_host_*_key

if [ ! -s "$K/scanner.hash" ]; then
	RAW="$(head -c 600 /dev/urandom | LC_ALL=C tr -dc 'A-HJ-NP-Za-km-z2-9')"
	PASSWORD="$(printf '%s' "$RAW" | cut -c1-20)"
	[ "${#PASSWORD}" -eq 20 ] || { echo "scan-sftp: could not make a password" >&2; exit 1; }
	HASH="$(printf '%s' "$PASSWORD" | openssl passwd -6 -stdin)"
	case "$HASH" in '$6$'*) ;; *) echo "scan-sftp: password hash failed" >&2; exit 1;; esac
	( umask 077
	  printf '%s' "$HASH" > "$K/scanner.hash"
	  printf 'Scanner (Scan to SFTP) password: %s\nUser: scanner   Port: 2222   Store directory: /inbox/<folder>\nType it into the scanner, then delete this file.\n' "$PASSWORD" > "$K/NEW-SCANNER-PASSWORD.txt" )
	echo "scan-sftp: NEW scanner password written to ~/umbrel/app-data/fafo-erpnext/scan-sftp/NEW-SCANNER-PASSWORD.txt (read it with sudo, then delete it)"
fi
echo "scanner:$(cat "$K/scanner.hash")" | chpasswd -e

CONF=/etc/scan-sftp/sshd_config
if [ "${SCAN_SFTP_LEGACY_SSH_RSA:-0}" = "1" ]; then
	# Only for a scanner that cannot connect otherwise: also offer ssh-rsa (SHA-1) host keys.
	cp /etc/scan-sftp/sshd_config /run/sshd_config.legacy
	sed -i '1a HostKeyAlgorithms +ssh-rsa\nPubkeyAcceptedAlgorithms +ssh-rsa' /run/sshd_config.legacy
	CONF=/run/sshd_config.legacy
fi
# Relays (data, not code): a box on the scanner's LAN can pass scans through to ANOTHER farm server's drop box over
# Tailscale, e.g. the office scanner -> umbrel.local:2223 -> OML:2222 when OML sits at another site. One line per relay
# in /keys/relays.conf:   <listen port 2223-2225> <target tailscale IP or name>:<port>   (# comments allowed)
# It is a plain TCP pass-through: the SSH session, password and host key are the TARGET's; nothing is stored here.
if [ -f "$K/relays.conf" ]; then
	grep -v '^[[:space:]]*#' "$K/relays.conf" | while read -r LPORT TARGET _rest; do
		[ -n "${LPORT:-}" ] || continue
		case "$LPORT" in 2223|2224|2225) ;; *) echo "scan-sftp: relay port $LPORT refused (use 2223-2225)" >&2; continue;; esac
		case "$TARGET" in *[!A-Za-z0-9.:_-]*|'') echo "scan-sftp: relay target '$TARGET' refused" >&2; continue;; esac
		case "$TARGET" in *:*) ;; *) TARGET="$TARGET:2222";; esac
		echo "scan-sftp: relay $LPORT -> $TARGET"
		( while true; do
			socat -d TCP-LISTEN:"$LPORT",fork,reuseaddr,keepalive TCP:"$TARGET",connect-timeout=10,keepalive || true
			sleep 5
		  done ) &
	done
fi

/usr/sbin/sshd -t -f "$CONF"
echo "scan-sftp: listening on 2222, inbox $(ls -ld /srv/inbox | awk '{print $1, $3}')"
exec /usr/sbin/sshd -D -e -f "$CONF"
