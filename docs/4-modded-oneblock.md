# Part 4: A modded server (your OneBlock world)

**The goal:** a copy of your modded OneBlock world from the Modrinth App, running in
the cloud next to the vanilla one. Switch between them with one command.

**How it works:** a modded world needs its own Minecraft version, mod loader and mods,
so it gets its own **server** on the same machine: a folder in `/srv/minecraft/servers/`.
The vanilla one you already have is called `main`. Only one runs at a time (one
machine, one address), and `mc-world` picks which.

```
/srv/minecraft/              ← "main": vanilla, its worlds, the shared whitelist
└── servers/
    └── oneblock/            ← its own loader, mods, config and worlds
```

The whitelist and ops are **shared**, so friends you've added can join both.

**Time:** 20 minutes. **Cost:** nothing extra. Backups of a modded server are bigger
(mods and config too), still pennies in S3.

> **New server needed once.** This adds a command to the server's setup script, so
> the next `tofu apply` builds a fresh server. Your world disk and everything on it
> stay. Anyone online gets kicked.

---

## Step 1: Rebuild the server with the new commands

From the `terraform` folder (same on Windows and Mac):

```bash
tofu plan      # it should replace aws_instance.server, and nothing with "world" in it
tofu apply
```

✅ **Check:** in a server shell, `sudo mc-world list` shows `* main`.

## Step 2: Export your modpack from the Modrinth App

The modpack file (`.mrpack`) lists your exact mods and versions, so the cloud copy
matches what you play.

1. Modrinth App → your OneBlock instance → the **⋯** menu → **Export modpack**.
2. Name it `oneblock` and save it to your Desktop.

✅ **Check:** `oneblock.mrpack` is on your Desktop.

> Playing a pack straight from Modrinth, unchanged? You can skip this file and use
> the pack's name from its Modrinth page instead (in Step 4).

## Step 3: Zip your world

In the Modrinth App: the instance → **⋯** → **Open folder**, then open `saves`.
**Close Minecraft first**, then zip the world folder itself (the one with `level.dat`):

| Windows | Mac |
|---|---|
| Right-click the world folder → **Compress to ZIP file** (Windows 11) or **Send to → Compressed (zipped) folder**. Move the zip to your Desktop. | Right-click the world folder → **Compress**. Move the zip to your Desktop. |

✅ **Check:** there's a `.zip` with your world's name on your Desktop.

## Step 4: Upload both

Drag and drop both files into the `import/` folder of the `minecraft-backups-…`
bucket in the S3 console, or from the `terraform` folder:

| Windows | Mac |
|---|---|
| `aws s3 cp "$HOME\Desktop\oneblock.mrpack" "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft`<br>`aws s3 cp "$HOME\Desktop\My OneBlock.zip" "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft` | `aws s3 cp ~/Desktop/oneblock.mrpack "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft`<br>`aws s3 cp ~/Desktop/"My OneBlock.zip" "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft` |

✅ **Check:** both show up in `import/` in the S3 console.

## Step 5: Build the modded server

Server on (`/start` in Discord), then in a **server shell**:

```bash
. /etc/minecraft.env
sudo env BACKUP_BUCKET="$BACKUP_BUCKET" mc-world add-modpack oneblock oneblock.mrpack
```

(Or, for an unchanged pack: `sudo mc-world add-modpack oneblock <pack-name-from-modrinth>`.)

It installs the right Java, the mod loader (Fabric, NeoForge or Forge) and every mod
that runs on a server. Client-only mods (shaders, minimaps, **Flashback**) are skipped:
it prints `skip (client only)` for each.

✅ **Check:** it ends with `server 'oneblock' is ready`.

## Step 6: Bring your world over and play

In the server shell:

```bash
sudo import-world.sh "My OneBlock.zip" oneblock
```

✅ **Check:** it ends with `now serving world 'My OneBlock' on server 'oneblock'`.
Modded servers take a minute or two to start. Then join from the **same Modrinth
instance** (the mods must match), at the usual address.

## Switching between servers and worlds

Server shell, the same for everyone:

| I want… | Command |
|---|---|
| See everything | `sudo mc-world list` |
| The vanilla server | `sudo mc-world use main` |
| OneBlock | `sudo mc-world use oneblock` |
| A specific world on a server | `sudo mc-world use main "Hidden Layers"` |

Each switch stops the live server (it saves and backs up), then starts the other.
The server remembers your choice, also after it turns itself off.

---

## Recording with Flashback

Flashback is a **client-side** mod: it records on your computer, from what your game
sees. Nothing goes on the server. Add it to your Modrinth instance as usual, join the
cloud server, and record. That's also why `add-modpack` skips it.

## Good to know

- **Same version, always.** Join with the exact instance you exported. A server mod
  missing from your game (or a different version) stops you joining, with a message
  that names the mod.
- **Backups:** a modded server backs up its whole folder (worlds, mods, config) to
  `backups/oneblock/` in S3. `main` still backs up to `backups/`.
- **Updating the pack:** export again, then build it under a new name
  (`add-modpack oneblock2 …`) and import a fresh backup of the world into it. The old
  one stays until you're happy. Never open a world in an *older* Minecraft version.
- **Crash on start?** `sudo journalctl -u minecraft -n 100` names the mod. A
  client-only mod that slipped through can be deleted from
  `/srv/minecraft/servers/oneblock/mods/`.
- **Memory:** modpacks are hungry. 12 GB (the default on `m7g.xlarge`) is plenty for
  most. Don't drop to `m7g.large` for a big pack.

## Ideas for later

- **A `/world` command in Discord** that runs `mc-world use …`. Look up `ssm:SendCommand`,
  and keep the bot's permission to this one instance.
- **Quilt packs** aren't supported yet. Look at `install_loader` in `server/mc-world`:
  how would you add it?
- **Performance:** try the `spark` mod on the server and compare tick times before and
  after adding a mod.

**Next:** [Part 5: Switch worlds from inside the game](5-world-menu.md)
