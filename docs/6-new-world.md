# Part 6: A brand new OneBlock or SkyBlock world

**The goal:** a fresh world on the server. Your other worlds stay as they are.

**How it works:** a world's terrain and hardcore setting are fixed when it's created. So a
script builds the world on a private copy of the server that nobody can join, checks that
the block or island is there, and moves it in.

**Time:** 5 minutes. **Cost:** nothing extra. **Needs:** the `oneblock` server from
[Part 4](4-modded-oneblock.md) and the menu from [Part 5](5-world-menu.md).
Starting with nothing? Do [Part 7](7-from-scratch.md) instead.

---

## Step 1: Create the world

Server on, then in a **server shell** (the same on Windows and Mac), get the script:

```bash
cd /tmp
curl -fsSLO https://raw.githubusercontent.com/kovacova/minecraft-server/main/server/new-world.sh
```

Then pick one. Change the name to whatever you like (letters, digits, spaces, `-` and `_`):

| I want… | Command |
|---|---|
| OneBlock | `sudo bash new-world.sh oneblock "Block Party OneBlock"` |
| SkyBlock | `sudo bash new-world.sh skyblock "Block Party SkyBlock"` |
| One life only | add `--hardcore` at the end |
| A particular seed | add `--seed 12345` at the end |

✅ **Check:** it ends with `is ready`. People can keep playing while it runs.

## Step 2: Put it in the menu

First the name players see, then the server, then the world's name from Step 1:

```bash
sudo mc-switch add "Block Party (OneBlock)" oneblock "Block Party OneBlock"
```

✅ **Check:** it says `is in the menu`.

## Step 3: Switch to it

This disconnects anyone who's playing, so look first with `sudo mc list`.

```bash
sudo mc-switch to "Block Party (OneBlock)"
```

✅ **Check:** it says `now playing Block Party (OneBlock)`. It's now also the default: the
world that opens when the server turns on.

---

## Good to know

- **The old world is backed up first.** If the new one doesn't start, the server goes back.
- **"Minecraft got stuck, trying again"** can happen with SkyBlock. Minecraft sometimes hangs
  while it creates such a world, so the script throws that attempt away and starts over.
- **Hardcore belongs to the world**, not to the server, so switching worlds switches it too.
- **Two errors in the log are normal** with OneBlock: `progress-adv.-manager` and
  `party-adv.-manager` fail to load, in every world that uses the pack.

## What our server runs

| | |
|---|---|
| Minecraft | 26.4.1, with Fabric loader 0.20.1 |
| Server mods | Fabric API 0.170.1+26.4.1, and the world menu from Part 5 |
| OneBlock | [OneBlock Reborn](https://modrinth.com/datapack/oneblock-reborn) 2.0.0-rc2 |
| SkyBlock | [Standard SkyBlock](https://modrinth.com/datapack/standard-skyblock) 2.1.8 and [SkyBlock Advancements](https://modrinth.com/datapack/skyblock-advancements) 1.0.13, both by BPR, adapted for 26.4 |
| ⭐ The New Year's world | Block Party (OneBlock), normal: seed `8854189162732103018` ([the story](../README.md#-the-new-years-world)) |
| OneBlock seeds | normal `8854189162732103018` ⭐, hardcore `-2103365044454978354` |
| SkyBlock seeds | normal `-1419328370222917371`, hardcore `-6588753661237912162` (both flower forest) |

> **The SkyBlock packs are home-made updates.** Officially they stop at Minecraft 26.2. Ours are in
> [`packs/`](../packs/README.md), with credit to their author and a list of what we changed.

## A shortcut for the Mac

`tools/mcserver` does the everyday things from a Mac terminal: `start`, `status`, `list`,
`use`, and `push` / `pull` to move a world between your Mac and the server. There's no
Windows version yet. In a terminal, in this repo's folder:

```bash
mkdir -p ~/bin ~/.config
cp tools/mcserver ~/bin/
cp tools/mcserver.env.example ~/.config/mcserver.env
open -e ~/.config/mcserver.env     # fill in your server's details
~/bin/mcserver status
```

✅ **Check:** it says whether the server is on.

- **Turn the server on by pressing Play:** put `~/bin/mcserver wake`, with its full path, in the
  Modrinth instance's **pre-launch** hook.
- **Careful with `pull`:** a world that was opened on 26.4.1 can't go back to an older Minecraft.
  Only pull it into an instance on the same version or newer.

## Ideas for later

- **A Windows version** of `mcserver`.
- **A `mcserver new` command** that runs this script for you.

**Next:** [Part 7: Rebuild this from scratch](7-from-scratch.md)
