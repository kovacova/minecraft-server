# AGENTS.md: working on minecraft-server

For any AI agent (or person) changing this repo. Read it all before changing anything.

## What this is

A Java Minecraft server on AWS, built with OpenTofu. The people using it are on
**Windows and Mac**, and the guides in `docs/` are written for someone new to AWS.

**Optimise for learning and simple instructions.** Understanding how it works matters
more than finishing fast, and a short clear step beats a complete one.

## The rules

### This repo is public
- **Never commit** AWS account IDs, account names, the SSO portal URL, anyone's email,
  Discord tokens, or anyone's real name. Those stay private.
- `*.tfvars`, `*.tfstate` and `.terraform/` are gitignored and must stay that way. Settings
  and state are personal.
- Before every push, grep the diff for secrets and 12-digit account numbers.

### Every instruction works on Windows *and* Mac
- Where commands differ, show both, side by side (a two-column table works well).
- Where they're identical, say "same on Windows and Mac".
- Label **server shell** commands: they run on Linux, so they're the same for everyone.
- Anything that runs on the server must keep **LF line endings** (`.gitattributes`). Git for
  Windows would otherwise add `\r`, and bash breaks on first boot. `*.ps1` stays CRLF.

### Guides are short
- Numbered steps, one action each, with a **✅ Check:** after each step.
- Explain *why* in one line, not a paragraph. Short beats complete.
- End with **"Ideas for later"**: open questions and hints.
- New guides go in `docs/N-name.md`, and are linked from the README and from the previous guide's "Next".

### The world is sacred
- The world lives on its **own EBS volume** with `prevent_destroy`. Never move it onto
  the root disk. Never remove `prevent_destroy`.
- `stop_instance_before_detaching = true` makes sure Minecraft saves before the disk is
  unplugged. Keep it.
- Every stop backs up to S3 (versioned, 30 days). Don't break `ExecStopPost`.
- **A world can only be opened by its own Minecraft version or newer.** Never set
  `minecraft_version` older than a world on the server. Warn loudly about snapshots:
  they upgrade *every* world on the server.

### Decisions that are theirs, not ours
- **The Minecraft EULA.** `accept_minecraft_eula` defaults to `false`, and a person sets it.
  Never default it to true or accept it in a script.
- Anything that costs real money every month. Say what it costs before adding it.

### The AWS account has guardrails
An organization policy (SCP) sits above admin in this account:
- **Montreal (`ca-central-1`) only.** Global services (IAM, STS, CloudFront, Route 53,
  ACM, KMS, S3 bucket listing, pricing, billing) are exempt.
- **Graviton instances up to `xlarge`** (t4g, m7g/m8g, c7g/c8g).
- No reserved instances, savings plans, Marketplace or domain purchases.

Design within these. An "explicit deny in a service control policy" error means the
guardrail, not a bug. Suggest widening to the owner. Don't work around it.

## How the code works (the non-obvious bits)

- **`server/cloud-init.sh.tftpl`** runs once, on first boot. It's a Terraform template: shell
  variables are written `$${like_this}`. Files embedded with `file()` (`mc-watch.py`,
  `mc-backup.sh`, `mc`, `mc-world`, `mc-launch`, `mc-switch`, `import-world.sh`) are **not** templated, so they use plain `${...}`.
- **Changing that template, or anything it embeds, replaces the server** on the next
  `tofu apply` (`user_data_replace_on_change`). That's safe thanks to the rules above, but
  it gives a new instance, and players get kicked. Say so in guides.
- **Java version:** read from Mojang's version metadata (`javaVersion.majorVersion`), never
  hardcoded. Minecraft 26.x needs Java 25. Hardcoding 21 once crash-looped the server.
- **Idle shutdown:** `mc-watch.timer` asks over RCON how many players are online. After 15
  empty minutes it stops Minecraft (which saves and backs up), then powers off. RCON (port 25575) is
  reachable only from the server itself, because the security group opens only 25565.
- **Several servers, one live:** `/srv/minecraft` is the vanilla server `main`; modded ones
  live in `/srv/minecraft/servers/<name>` (built from a `.mrpack` by `mc-world add-modpack`).
  The live one's name is in `/srv/minecraft/.live-server`. Each server folder holds `.mc-java`
  and `.mc-launch`, which `mc-launch` (systemd's `ExecStart`) reads. Backups, RCON and imports
  all follow the live server. Whitelist and ops in other servers are symlinks to main's.
  Server scripts run on Amazon Linux 2023's Python 3.9: no `match`, no `X | Y` types.
- **Difficulty and game mode leak between worlds** unless you stop them: Minecraft takes both
  from `server.properties` on every start, not from the world. `mc-world point` copies them
  from the chosen world's `level.dat`. Hardcore does come from the world.
- **In-game world menu:** `WorldSwitcher.java` (a server-side Fabric mod, compiled on the
  server by `mc-switch add`) only writes a world id to `/run/mc-switch/request/world`.
  `mc-switch` runs as root, so it must keep treating that file as hostile: only ids from
  `/srv/minecraft/.world-menu.json`, and files in `/srv/minecraft` written as the minecraft user.
- **New OneBlock and SkyBlock worlds** need their terrain and `hardcore` set *before* they are
  created, so `new-world.sh` builds them on a separate copy. It is not in the setup script.
  Minecraft sometimes hangs while creating a SkyBlock world, so it retries.
- **The SkyBlock packs are unofficial ports** (the official ones stop at 26.2), in `packs/` with their MIT
  licence and a list of our changes. `new-world.sh` downloads them from this repo's `main` branch and
  checks their checksums, so a changed pack needs a new checksum. OneBlock Reborn is all rights
  reserved: never commit it.
- **`docs/7-from-scratch.md` must work for a stranger** with their own AWS account and no access to our
  bucket. When a version changes, update it, `packs/block-party-server.mrpack` and `example.tfvars` too.
- **Write every notable change in `CHANGELOG.md`**, dated, in words a non-engineer understands.
- **`tools/mcserver`** reads personal details (instance id, address) from `~/.config/mcserver.env`.
  Never put them in the script. Its remote commands share one temp file: run one at a time.
- **User data is limited to 16 KB**, zipped (`base64gzip`). It's at about 14. The menu's source
  goes through S3 (`setup/`) for that reason.
- **No SSH.** A shell is SSM Session Manager (`tofu output shell`). Don't open port 22.
- **The Discord bot** (`bot/index.mjs`): no dependencies, and it verifies Discord's Ed25519
  signature with Node's crypto. Its IAM role may describe instances and **start only this
  one**. Keep it least-privilege: every new ability is a deliberate, named permission.
- **The Elastic IP** is the fixed address the bot reports.

## Testing

- `tofu validate`, then render the cloud-init template with `tofu console` and run
  `bash -n` on the result. `python3 -m py_compile` and `bash -n` on the scripts.
- **Never call `/start`, `StartInstances` or anything else with side effects against the
  real account while testing.** A test once started the real server by accident. Use
  `--dry-run`, read-only calls, or mocks.
- The real test is a `tofu apply` by the account's user. Say plainly what was and wasn't tested.

## Commits

- Imperative subject under ~60 characters that says what changed. A body only when the *why*
  isn't obvious. Batch by meaning.
- Push after committing. Never force-push.
