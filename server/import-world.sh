#!/bin/bash
# Bring a world uploaded to s3://<bucket>/import/<name>.zip onto a server, and make it live.
# Run on the server:  sudo import-world.sh MyWorld.zip [server]
# [server] defaults to the live one; see `sudo mc-world list`.
# The live world is backed up first (the stop does that). A world with the same
# name is kept beside the new one as <name>.before-import.<time>.
set -euo pipefail
source /etc/minecraft.env
zip="${1:?usage: import-world.sh <file>.zip [server]}"
server="${2:-$(cat /srv/minecraft/.live-server 2>/dev/null || echo main)}"
dir="$(/usr/local/bin/mc-world dir "$server")"
[ -f "$dir/.mc-launch" ] || { echo "no server called '$server'. See: sudo mc-world list"; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
aws s3 cp --only-show-errors "s3://$BACKUP_BUCKET/import/$zip" "$tmp/world.zip"
unzip -q "$tmp/world.zip" -d "$tmp/out"

# The zip holds the world folder itself; level.dat marks its top.
found="$(find "$tmp/out" -maxdepth 3 -name level.dat | head -1)"
[ -n "$found" ] || { echo "no level.dat in $zip - is it a Minecraft world?"; exit 1; }
top="$(dirname "$found")"
name="$(basename "$top")"
[ "$top" = "$tmp/out" ] && name="${zip%.zip}"   # zipped from inside the folder

systemctl stop minecraft.service   # saves and backs up the live world

cd "$dir"
[ -d "$name" ] && mv "$name" "$name.before-import.$(date +%s)"
mv "$top" "./$name"
sed -i "s/^level-name=.*/level-name=$name/" server.properties
grep -q '^level-name=' server.properties || echo "level-name=$name" >> server.properties
chown -R minecraft:minecraft "$name" server.properties
echo "$server" > /srv/minecraft/.live-server

systemctl start minecraft.service
echo "now serving world '$name' on server '$server'"
