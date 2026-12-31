#!/bin/bash
# Refreshes the Aersia player's roster files from vipvgm.net (weekly, alex's crontab).
# A live file is replaced only by a complete, valid roster, so any failure keeps the last good copy.
# Results go to the journal: journalctl -t aersia-roster

ROSTER_DIR="${ROSTER_DIR:-/var/www/aersia/roster}"
BASE_URL="${BASE_URL:-https://www.vipvgm.net}"

FILES=(
    "roster.min.json"
    "roster-mellow.min.json"
    "roster-exiled.min.json"
)

failed=0
for FILE in "${FILES[@]}"; do
    new="$ROSTER_DIR/.$FILE.new"      # same folder, so the final mv is a single step
    if ! error=$(curl -fsS --max-time 60 -o "$new" "$BASE_URL/$FILE" 2>&1); then
        logger -s -t aersia-roster -p user.err "kept the old $FILE: $error"
        failed=1
    elif ! jq -e '(.url | type == "string") and (.ext | type == "string") and (.tracks | type == "array" and length > 0)' "$new" >/dev/null 2>&1; then
        logger -s -t aersia-roster -p user.err "kept the old $FILE: the download isn't a roster"
        failed=1
    elif chmod 644 "$new" && mv -f "$new" "$ROSTER_DIR/$FILE"; then
        logger -t aersia-roster "updated $FILE ($(jq '.tracks | length' "$ROSTER_DIR/$FILE") tracks)"
    else
        logger -s -t aersia-roster -p user.err "kept the old $FILE: could not replace it"
        failed=1
    fi
    rm -f "$new"
done
exit $failed
