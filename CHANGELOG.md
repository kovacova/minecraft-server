# What changed, and when

Newest first, in plain words. Technical details are in the guides.

## 2 January 2027: press Play, and the server wakes up

**A guide to the launch hook** ([Part 8](docs/8-wake-on-play.md)): the Modrinth App can turn the
server on while Minecraft loads.
*Why:* after the move to 26.4.1 we played from a new profile, which didn't have the hook. The server
stayed asleep and looked broken. Every new profile needs the hook set up again.

## 31 December 2026, later: anyone can rebuild this

**A guide that starts from nothing** ([Part 7](docs/7-from-scratch.md)): your own account, your own
server, the same four worlds, fresh.
*Why:* so whoever loves these worlds can bring them back one day, without needing us.

**The SkyBlock packs are now in this repo** ([packs](packs/README.md)), with thanks to their author,
BPR02, who allows sharing. Before, only our own server could get them.

**The seeds of the OneBlock worlds are written down** ([Part 6](docs/6-new-world.md)).

**Fixed for new servers:** the world script stopped on a server that had just been made, the command
that adds a modded server was missing a setting, and the example settings had an old Minecraft version.

## 31 December 2026: Block Party

⭐ **The New Year's world:** we saw in 2027 on **Block Party (OneBlock)**, the normal one, not hardcore.
Seed `8854189162732103018`, Minecraft 26.4.1, OneBlock Reborn 2.0.0-rc2
([more](README.md#-the-new-years-world)).

**Four new worlds.** Block Party comes as OneBlock and as SkyBlock, each in a normal and a
hardcore version. Normal OneBlock is the default: the world you land in.
*Why:* a fresh start, with the risky version there for whoever wants it.

**Minecraft 26.4 → 26.4.1.** You now need 26.4.1 to join. 26.4 can't connect any more.
*Why:* so everyone, and every world, is on the newest version. All worlds were backed up
first. Once a world has been opened on 26.4.1, it can't go back to 26.4.

**A script that makes new worlds** (`server/new-world.sh`, [Part 6](docs/6-new-world.md)).
*Why:* these worlds need special settings at the moment they're created. Doing it by hand is
easy to get wrong, and the script never touches the world people are playing in.

**A Mac command for everyday things** (`tools/mcserver`): turn the server on, see who's
playing, move worlds back and forth. It was already in use, and is now saved here, with the
private details taken out.

**The Worlds menu is now in this repo.** It was built on 25 December, but had never been
uploaded.

*Known problem:* Minecraft sometimes froze while creating a new SkyBlock world. The script
notices and tries again. We haven't seen it while playing, but exploring SkyBlock hasn't been
tested much.

## 25 December 2026: change worlds from inside the game

**A Worlds button in the pause menu** ([Part 5](docs/5-world-menu.md)). Pick a world, and the
server saves, makes a backup and opens the other one. If that fails, it goes back.
*Why:* before this, changing worlds meant typing commands on the server.

**The setup script is now compressed.** It had grown past the size the cloud provider allows,
so rebuilding the server would have failed.

## 20 December 2026: OneBlock joins the server

**Several servers on one machine** ([Part 4](docs/4-modded-oneblock.md)). A modded OneBlock
server can live next to the plain Minecraft one, each with its own version and mods.
