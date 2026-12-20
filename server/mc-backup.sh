#!/bin/bash
# Archive the live server's world and settings to S3. Runs after every server stop
# (ExecStopPost), and by hand: sudo /usr/local/bin/mc-backup.sh
#   main      -> backups/<time>.tar.gz           (the world and its settings)
#   any other -> backups/<server>/<time>.tar.gz  (its whole folder: worlds, mods, config)
set -euo pipefail
source /etc/minecraft.env
server="$(cat /srv/minecraft/.live-server 2>/dev/null || true)"
server="${server:-main}"
cd "$(/usr/local/bin/mc-world dir "$server")"

level="$(sed -n 's/^level-name=//p' server.properties)"
level="${level:-world}"
[ -d "$level" ] || { echo "no world folder '$level' yet, nothing to back up"; exit 0; }

stamp="$(date -u +%Y-%m-%dT%H%MZ)"
archive="/tmp/minecraft-$stamp.tar.gz"
if [ "$server" = main ]; then
  key="backups/$stamp.tar.gz"
  tar -czf "$archive" "$level" server.properties whitelist.json ops.json banned-players.json 2>/dev/null \
    || tar -czf "$archive" "$level"
else
  # Everything except what the loader downloads again by itself.
  key="backups/$server/$stamp.tar.gz"
  tar -czf "$archive" --exclude=./libraries --exclude=./versions --exclude=./.fabric \
    --exclude=./logs --exclude=./crash-reports --exclude='*.before-import.*' .
fi
aws s3 cp --only-show-errors "$archive" "s3://$BACKUP_BUCKET/$key"
rm -f "$archive"
echo "backed up $server/$level to s3://$BACKUP_BUCKET/$key"
