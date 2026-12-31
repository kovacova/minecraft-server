#!/bin/bash
# Make a brand new OneBlock or SkyBlock world next to the ones you have.
# Run on the server:
#   sudo bash new-world.sh oneblock "World Name" [--hardcore] [--seed N]
#   sudo bash new-world.sh skyblock "World Name" [--hardcore] [--seed N]
# Survival on hard difficulty, keep inventory on. With --hardcore, one death ends it.
#
# The world is built on a private copy of the server that nobody can join, because its
# terrain and hardcore setting are fixed when it's created. Nothing live changes: it ends
# by printing the two commands that put the world in the menu and switch to it.
set -euo pipefail
usage() { sed -n '3,6s/^# *//p' "$0"; exit 1; }

kind="${1:-}"; name="${2:-}"; [ $# -ge 2 ] || usage; shift 2
hardcore=false; seed=""
while [ $# -gt 0 ]; do
  case "$1" in
    --hardcore) hardcore=true; shift;;
    --seed) [[ "${2:-}" =~ ^-?[0-9]+$ ]] || usage; seed="$2"; shift 2;;
    *) usage;;
  esac
done
[[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9\ _-]*$ ]] || { echo "a world's name can have letters, digits, spaces, - and _"; exit 1; }

# shellcheck source=/dev/null
source /etc/minecraft.env
case "$kind" in
  oneblock)  # an empty superflat world, so the block floats in the void
    level_type='minecraft\:flat'
    generator='{"biome"\:"minecraft\:plains","layers"\:[],"structure_overrides"\:["minecraft\:strongholds","minecraft\:villages"],"features"\:false,"lakes"\:false}';;
  skyblock)  # normal biomes and structure spots; the data pack removes the blocks
    level_type='minecraft\:normal'; generator='{}';;
  *) usage;;
esac

server="$(/usr/local/bin/mc-world dir oneblock)"
copy=/srv/minecraft/.new-world
[ -f "$server/.mc-launch" ] || { echo "there's no 'oneblock' server yet, see docs/4-modded-oneblock.md"; exit 1; }
for part in .fabric libraries versions; do
  [ -d "$server/$part" ] || { echo "start the 'oneblock' server once first: sudo mc-world use oneblock"; exit 1; }
done
[ ! -e "$server/$name" ] || { echo "'$name' already exists, pick another name"; exit 1; }
[ ! -e "$copy" ] || { echo "$copy is left over from an earlier try. Look inside, then delete it"; exit 1; }

trap 'systemctl stop mc-new-world 2>/dev/null || true; systemctl reset-failed mc-new-world 2>/dev/null || true; rm -rf "$copy"' EXIT
packs="$copy/$name/datapacks"; mkdir -p "$packs"
check() { echo "$1  $packs/$2" | sha512sum -c --quiet; }
if [ "$kind" = oneblock ]; then
  # OneBlock Reborn 2.0.0-rc2, https://modrinth.com/datapack/oneblock-reborn
  f=OneBlock_Reborn_2.0.0.zip
  curl -fsSL -o "$packs/$f" "https://cdn.modrinth.com/data/rjoxKH4R/versions/fOjnLz8l/$f"
  check 1b70d495956562d69158dde8c211c65b7ad81f70e57d2bc2a8070864a5114a622ff43f5e066db251028ead8d9aa2b0e744b559c928735dc8878299ee39aa5073 "$f"
else
  # Unofficial 26.4 ports of BPR's packs (MIT), kept in this repo: see packs/README.md
  for f in Standard_SkyBlock_2.1.8_port_26.4.zip SkyBlock_Advancements_1.0.13_port_26.4.zip; do
    curl -fsSL -o "$packs/$f" "https://raw.githubusercontent.com/kovacova/minecraft-server/main/packs/$f"
  done
  check dbdee417e1030c24a6973fe2cd00e8cbadf436125d3938c52b1b2f43a35118e000f063cade37f7979843e112b9a7e9c78ef4202b0090278fe0e72b5aac58cb78 Standard_SkyBlock_2.1.8_port_26.4.zip
  check 7ae9333567a59705b50d98a410fddf5d612fd0fdefc595adf2435c413a2ec450b19751b46a524429b7005f9501e190f5fbff01af96c652b9ae741d8a99541daa SkyBlock_Advancements_1.0.13_port_26.4.zip
fi

(cd "$server" && cp -a .fabric .mc-java .mc-launch eula.txt fabric-server.jar libraries versions mods server.properties "$copy/")
[ ! -d "$server/config" ] || cp -a "$server/config" "$copy/"  # a brand new server may not have one
cd "$copy"
# Other ports, reachable only from this machine. Then the world's own settings.
sed -i -E '/^(server-ip|server-port|rcon\.port|level-name|level-seed|level-type|generator-settings|hardcore|difficulty|gamemode|pause-when-empty-seconds)=/d' server.properties
cat >> server.properties <<EOF
server-ip=127.0.0.1
server-port=25566
rcon.port=25576
level-name=$name
level-seed=$seed
hardcore=$hardcore
difficulty=hard
gamemode=survival
pause-when-empty-seconds=0
level-type=$level_type
generator-settings=$generator
EOF
chown -R minecraft:minecraft "$copy"

# shellcheck disable=SC2046 # .mc-launch holds several arguments on purpose
# Its messages come from the system journal: Minecraft's own log file isn't always written.
says() { journalctl -u mc-new-world --since "@$started" --no-pager -o cat | grep "$1" >/dev/null; }
start_copy() {
  started="$(date +%s)"
  systemd-run --quiet --unit=mc-new-world --uid=minecraft --gid=minecraft --working-directory="$copy" \
    "$(cat .mc-java)" -Xms1G -Xmx2G $(cat .mc-launch)
}
# Minecraft 26.4 sometimes hangs while it starts a brand new SkyBlock world ("Requested chunk
# unavailable during world generation"). It's a matter of luck, so throw that one away and retry.
echo "creating '$name'..."
for try in 1 2 3 4; do
  start_copy
  for _ in $(seq 60); do
    sleep 1
    if says 'RCON running'; then break 2; fi
    if says 'Exception generating new chunk'; then break; fi
  done
  [ "$try" -lt 4 ] || { echo "it didn't start in 4 tries, so nothing was added"; exit 1; }
  echo "Minecraft got stuck, trying again..."
  systemctl kill -s KILL mc-new-world 2>/dev/null || true
  sleep 3; systemctl reset-failed mc-new-world 2>/dev/null || true
  find "$copy/$name" -mindepth 1 -maxdepth 1 ! -name datapacks -exec rm -rf {} +
done

python3 - "$copy" "$kind" <<'PY'
import importlib.util
import re
import sys
import time

spec = importlib.util.spec_from_file_location("watch", "/usr/local/bin/mc-watch.py")
watch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(watch)
watch.live_dir = lambda: sys.argv[1]  # talk to the copy, not to the live server


def wait_for(command: str, seconds: int) -> None:
    for _ in range(seconds):
        try:
            if "passed" in watch.rcon(command):
                return
        except (OSError, RuntimeError):
            pass
        time.sleep(1)
    sys.exit(f"this never came true, so nothing was added: {command}")


if sys.argv[2] == "oneblock":
    wait_for("execute unless block 0 62 0 air", 30)
else:
    wait_for("execute unless entity @a", 30)  # true as soon as the server answers
    # The pack builds its islands when the first player joins, while that player falls.
    # Build them now instead, and make everyone arrive on the island, not next to it.
    watch.rcon("function skyvoid_worldgen:v2.0/load")
    time.sleep(3)  # it lets go of the island's chunk when it's done, so hold on to it after that
    watch.rcon("forceload add ~ ~ ~ ~32")
    wait_for("execute if block ~ 63 ~ bedrock if block ~ 65 ~ grass_block if block ~ 66 ~ air if block ~ 67 ~ air", 20)
    wait_for("execute if block ~ 66 ~32 chest", 10)
    if "passed" not in watch.rcon("execute if biome ~ 66 ~ flower_forest"):
        print("note: the island isn't in a flower forest")
    watch.rcon("setworldspawn ~ 66 ~")
    watch.rcon("gamerule respawn_radius 0")
    watch.rcon("forceload remove all")
print(watch.rcon("gamerule keep_inventory true"))
print(re.sub(r"[\[\]]", "", watch.rcon("seed")))
watch.rcon("save-all flush")
PY

systemctl stop mc-new-world 2>/dev/null || true  # Java "fails" with 143 when stopped
mv "$copy/$name" "$server/$name"
cat <<EOF
'$name' is ready. Nothing live has changed yet. To play it:
  sudo mc-switch add "$name" oneblock "$name"
  sudo mc-switch to "$name"
EOF
