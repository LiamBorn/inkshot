#!/bin/sh
# Wait for the shared Studio lock, then take the place-wide playtest lock too (both owner files: who, what, until).
#   sh take_both_locks.sh "<what>" <minutes>
SL="/Users/liamsantos/Roblox Splatoon/reference/audit_cleanup/.studio_lock"
PL="/Users/liamsantos/Roblox Splatoon/reference/admin_dashboard/build/.playtest_lock"
WHAT="$1"; MIN="${2:-12}"
while :; do
	if mkdir "$SL" 2>/dev/null; then
		if mkdir "$PL" 2>/dev/null; then
			NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
			UNTIL=$(date -u -v+"${MIN}"M +"%H:%M:%SZ")
			for L in "$SL" "$PL"; do
				printf 'own-textures (round 8 D, "Own particle textures")\nwhat: %s\nstudio f5befaa2\nfrom: %s\nuntil: %s (at most %s min)\n' "$WHAT" "$NOW" "$UNTIL" "$MIN" > "$L/owner"
			done
			echo "TAKEN BOTH $NOW until $UNTIL"
			exit 0
		fi
		rmdir "$SL"  # the playtest lock is someone else's: give the studio lock back and wait
	fi
	sleep 15
done
