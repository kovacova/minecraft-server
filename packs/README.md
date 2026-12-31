# packs

What the server needs that you can't simply download elsewhere. `server/new-world.sh` and
[Part 7](../docs/7-from-scratch.md) use these files.

| File | What it is |
|---|---|
| `Standard_SkyBlock_2.1.8_port_26.4.zip` | The SkyBlock islands and the empty world around them |
| `SkyBlock_Advancements_1.0.13_port_26.4.zip` | Advancements that guide you through SkyBlock |
| `SkyBlock_Advancements_pictures.zip` | Optional *resource* pack for your own game: two pictures inside the advancements |
| `block-party-server.mrpack` | A list, not a download: Minecraft 26.4.1, Fabric loader 0.20.1, Fabric API 0.170.1 |

OneBlock isn't here because its licence doesn't allow sharing copies. The script downloads it
from [its own page](https://modrinth.com/datapack/oneblock-reborn).

## Credit

The three SkyBlock files are the work of **BPR02 (BPR / EpyonProjects)**, from
[SkyBlock_Collection](https://github.com/BPR02/SkyBlock_Collection), under the MIT licence:
[LICENSE-SkyBlock.txt](LICENSE-SkyBlock.txt). **These are unofficial copies**, changed to run on
Minecraft 26.4 and 26.4.1. Please don't report problems with them to the author.

**First check for an official version** for your Minecraft:
[Standard SkyBlock](https://modrinth.com/datapack/standard-skyblock) ·
[SkyBlock Advancements](https://modrinth.com/datapack/skyblock-advancements). If there is one, use that.

## What we changed (26.2 → 26.4)

Minecraft changes the format of these files between versions, and often ignores what it doesn't
understand without saying so. To redo this for a later version, start from the official 26.2
files, compare them with ours, and check the "Data pack" part of each version's changelog on
minecraft.net.

**Both packs:** `pack.mcmeta` says format 129.

**Standard SkyBlock 2.1.8**
- **Biomes:** `spawners` and `spawn_costs` became the attribute `gameplay/natural_mob_spawns`,
  and `creature_spawn_probability` became `gameplay/creature_world_gen_spawn_probability`.
- **New biomes** added, so they're empty too: `dappled_forest`, `ice_caves`.
- **New structure** emptied: 297 abandoned camp pieces, with every block replaced by air.
- **Features:** the folder `configured_feature` is now `feature`, and the settings that were
  inside `config` moved up a level.
- **Terrain** (`noise_settings`, `noise`): rewritten in the new format. `surface_rule` became
  `material_rule`, and `amplitudes` became `base_octave` with `amplitude_modifiers`.
- **Blocks to clear** (`final_purge`): the new blocks added.
- **Chest on the sand island:** `functions` became `modifier`. Miss this one and the chest quietly
  gives 1 obsidian instead of 10, which isn't enough for a Nether portal.

**SkyBlock Advancements 1.0.13**
- **Conditions:** `condition` became `type`, a list became a single condition or `all_of`, and
  names inside got `minecraft:` in front.
- **The pictures** moved out into their own resource pack.

**After any port, look in a test world:** the island and its chest, the sand island (10 obsidian),
the Nether island, and that there's nothing but air in between.
