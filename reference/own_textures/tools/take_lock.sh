#!/bin/sh
# Wait for the shared Studio lock and take it: mkdir every 15 s, then write the owner file.
#   sh take_lock.sh "<what>" <minutes>
LOCK="/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/.studio_lock"
WHAT="$1"; MIN="${2:-10}"
while :; do
	if mkdir "$LOCK" 2>/dev/null; then
		NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
		UNTIL=$(date -u -v+"${MIN}"M +"%H:%M:%SZ")
		printf 'own-textures (round 8 D, "Own particle textures")\nwhat: %s\nstudio f5befaa2\nfrom: %s\nuntil: %s (at most 15 min)\n' "$WHAT" "$NOW" "$UNTIL" > "$LOCK/owner"
		echo "TAKEN $NOW until $UNTIL"
		exit 0
	fi
	sleep 15
done
