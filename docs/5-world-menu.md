# Part 5: Switch worlds from inside the game

**The goal:** press **Esc**, click **Worlds**, pick one. No server shell needed.

![The Worlds button on the pause menu, the list, the confirm screen, and the goodbye message](images/world-menu.png)

**How it works:** a small mod on the *server* shows the menu, so players install nothing
(these screens are part of Minecraft). The mod can't touch the server itself. It only
writes the chosen world's id in a file, and `mc-switch`, outside the game, does the rest:

```
click → 10 s countdown → save + backup → open the other world → check it runs
                              │                                      │
                      backup failed: stay                  doesn't start: go back
```

Each world keeps its own items, progress, difficulty, game mode and hardcore setting.

**Time:** 5 minutes. **Cost:** nothing extra. **Works on:** Fabric servers with Fabric
API (like `oneblock` from Part 4), not on the vanilla `main`.

---

## Step 1: Put your worlds in the menu

Server on, then in a **server shell** (the same for everyone). First see their names:

```bash
sudo mc-world list
```

Then add each one: the name players see, the server, the world's folder.

```bash
sudo mc-switch add "SkyNest" oneblock SkyNest
sudo mc-switch add "SkyNest (old)" oneblock SkyNest-old
```

✅ **Check:** each line ends with `is in the menu`.

> A folder called `….before-import.…` is refused, because backups skip those. Rename it
> first (while it's not the live one): `sudo mv "old name" SkyNest-old`.

## Step 2: Choose who may switch

Everyone sees the menu, but only the people you list here can use it. Being an operator
isn't enough.

```bash
sudo mc-switch allow YourMinecraftName
```

✅ **Check:** your name is behind `Who may switch:`.

## Step 3: Restart once

```bash
sudo systemctl restart minecraft
```

✅ **Check:** join, press **Esc**, and there's a **Worlds** button. `/worlds` opens the same menu.

---

## Good to know

- **Everyone gets disconnected** for 15 to 30 seconds. Rejoin with the same server entry.
- **From the server shell:** `sudo mc-switch to "SkyNest (old)"`, without the countdown.
- **Just added a world?** The pause-menu button shows it after the next restart or switch. Typing
  `/worlds` in the chat shows it straight away.
- **Something went wrong?** `sudo journalctl -u mc-switch` tells the story of each switch.
- **New Minecraft version on that server?** `sudo mc-switch remove "SkyNest"`, then `add` it
  again: that rebuilds the menu for the new version.
- **Take the menu away:** delete `mods/world-switcher.jar` from the server's folder and restart.

## Ideas for later

- **Read `server/mc-switch`:** why does it look the world up in a list, instead of using
  what the game wrote?
- **A picture or description per world** in the menu. Look up "dialog body" on the Minecraft wiki.
- **A cancel button** during the countdown. Where in `WorldSwitcher.java` would it go?

**Next:** [Part 6: A brand new OneBlock or SkyBlock world](6-new-world.md)
