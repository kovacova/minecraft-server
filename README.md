# minecraft-server

A Java Minecraft server on AWS that costs almost nothing when nobody is playing.
It lives in its own AWS account, in Montreal (`ca-central-1`), and turns itself off
after 15 minutes with no players online.

> **Step-by-step guides:** [1. A fixed address](docs/1-static-ip.md) · [2. The Discord bot](docs/2-discord-bot.md) · [3. More than one world](docs/3-multiple-worlds.md) · [4. A modded server](docs/4-modded-oneblock.md) · [5. Switch worlds in the game](docs/5-world-menu.md) · [6. A new OneBlock or SkyBlock world](docs/6-new-world.md) · [7. Rebuild it from scratch](docs/7-from-scratch.md) · [8. Wake it by pressing Play](docs/8-wake-on-play.md) · [What changed, and when](CHANGELOG.md)

## ⭐ The New Year's world

**This is the one we played on 31 December 2026, as 2027 arrived in Slovakia.** 🎆

| | |
|---|---|
| World | **Block Party (OneBlock)**, the normal one, **not** hardcore |
| Seed | **`8854189162732103018`** |
| Minecraft | Java 26.4.1 |
| Data pack | [OneBlock Reborn](https://modrinth.com/datapack/oneblock-reborn) 2.0.0-rc2 |
| Settings | Survival, hard, keep inventory on |

*Why not hardcore?* It was a party, and nobody wanted ugly stakes in multiplayer. Good call: we
almost died 30 minutes in.

To make it again, on a server set up with [Part 7](docs/7-from-scratch.md)
([how to run this](docs/6-new-world.md)):

```bash
sudo bash new-world.sh oneblock "New Years Block Party" --seed 8854189162732103018
```

The seed brings back the same start, **not** what we built. The played world itself is kept
privately, not on GitHub.

## In plain words

**What this is.** One Minecraft server in the cloud. It holds many worlds and runs one at a
time. When nobody has played for 15 minutes it saves, makes a backup and turns itself off,
because a server that's off costs almost nothing.

**What this repo is.** The recipe book: everything needed to build the server again. The
worlds themselves are *not* in here. They live on the server, with backups in the cloud
that are kept for 30 days.

| I want to… | Do this |
|---|---|
| **Turn it on** | `/start` in Discord, or `mcserver start` on a Mac ([setup](docs/6-new-world.md#a-shortcut-for-the-mac)). Give it a minute or two. Or let [Modrinth's Play button do it](docs/8-wake-on-play.md). |
| **Join** | Minecraft Java **26.4.1**, the same version as the server. No mods needed. The address is private, so ask the owner. |
| **Let a friend in** | The server only lets in people on its list. The owner adds them: `sudo mc whitelist add TheirName` in a server shell. |
| **Change worlds** | In the game: **Esc** → **Worlds**. Everyone is disconnected for about a minute, then joins again. Only people the owner chose can do this. |
| **Make a new world** | [Part 6](docs/6-new-world.md). |
| **Build my own server like this** | [Part 7](docs/7-from-scratch.md), from nothing, step by step. You get fresh worlds, not the ones we built in. |
| **Stop it** | Just leave the game. |

### The worlds

| In the menu | What it is | If you die |
|---|---|---|
| ⭐ **Block Party (OneBlock)**, the default and [the New Year's world](#-the-new-years-world) | One block in the void. Break it, and another one appears. | You respawn with your items |
| **Block Party (OneBlock, Hardcore)** | The same, with one life | You can only watch |
| **Block Party (SkyBlock)** | The classic: a small island in the sky, in a flower forest | You respawn with your items |
| **Block Party (SkyBlock, Hardcore)** | The same, with one life | You can only watch |
| **SkyNest** and its other versions | Earlier OneBlock worlds, hardcore | You can only watch |

All of them are on hard difficulty. "Default" means the world that opens when the server
turns on. That's always **the last world anyone switched to**, so if you visit another one,
switch back when you're done.

---

*From here on it gets technical.*

This README explains *why* as well as *how*. Read the why, because it's the part that
transfers to every other cloud project.

## What's already true about the account

> This is about the original owner's account. Using your own? Skip to [Part 7](docs/7-from-scratch.md).

You're a **full admin** in the Minecraft account. In Montreal (`ca-central-1`) you can
build anything: Lambda, API Gateway, DynamoDB, S3, IAM roles and policies, CloudWatch,
SQS/SNS, EventBridge, containers, databases, servers.

The organization's management account puts **guardrails** (a Service Control Policy)
above that. Admin can't override them, and neither can root. Nobody in this account can:

- use any region except `ca-central-1`
- launch anything except ARM (Graviton) instances up to `xlarge` (16 GB)
- buy reserved capacity, savings plans, Marketplace products or domains
- leave the organization or close the account

A few AWS services only answer from US East, even for a Montreal account, so the region
rule has exceptions for them: IAM, STS, listing S3 buckets and regions, certificates
(ACM, for CloudFront), KMS, CloudFront, Route 53, CloudWatch reads, pricing, billing
and support. If something is refused with an *explicit deny in a service control
policy*, that's the guardrail, not your IAM. Ask for it to be widened if it's reasonable.

Budget alerts email the owner at $10 and $25 a month. Break whatever you like. The walls hold.

## Architecture

```
            you (Minecraft client)
                    │ tcp/25565
┌─── VPC 10.42.0.0/16 ──────────────────────────────────┐
│  public subnet (ca-central-1a)                         │
│  ┌─ EC2 m7g.xlarge, Amazon Linux 2023 ─────────────┐   │
│  │ minecraft.service   mc-launch → the live server │   │
│  │ mc-watch.timer      empty 15 min → shutdown     │   │
│  │ /srv/minecraft  ◄── separate EBS disk (world)   │   │
│  └───────────┬─────────────────────────────────────┘   │
└──────────────┼─────────────────────────────────────────┘
               │ every stop: tar.gz ──► S3 minecraft-backups-<account>
   you ── SSM Session Manager (no SSH port, no key file) ──► shell
```

Decisions worth understanding:

| Choice | Why |
|---|---|
| World on its **own EBS volume** with `prevent_destroy` | Rebuild or resize the server freely; the world survives. Terraform refuses to delete the disk. |
| **No SSH, no port 22** | Session Manager authenticates with your AWS login. Nothing to brute-force, no `.pem` to lose. |
| `instance_initiated_shutdown_behavior = "stop"` | `shutdown -h now` inside the box *stops* the instance (disk kept, compute billing ends) rather than terminating it. |
| Backups on **every stop** | `ExecStopPost` runs after Java saves, while the network is still up. S3 versioning plus a 30-day expiry. |
| Whitelist on by default | The server has a public IP. Anyone can find it. |
| **Graviton (ARM)** | ~20% cheaper than x86 for the same performance; Java doesn't care. |

## First-time setup (laptop)

Install the tools, then **open a new terminal window** so it finds them:

| Windows (PowerShell) | Mac (Terminal) |
|---|---|
| `winget install Amazon.AWSCLI OpenTofu.Tofu Git.Git Amazon.SessionManagerPlugin` | `brew install awscli opentofu git`<br>`brew install --cask session-manager-plugin` |

Then, the same on both:

```bash
aws configure sso                 # start URL: the sign-in link from the invite email
                                  # region: ca-central-1, account: the Minecraft one,
                                  # role: the admin one, profile name: minecraft
aws sso login --profile minecraft
aws sts get-caller-identity --profile minecraft   # should name the Minecraft account
```

Most commands below are identical in PowerShell and Mac Terminal. Where they differ,
both are shown. Commands marked **server shell** run on the server (Linux), so
they're the same whoever types them.

## Deploy

Make your settings file and open it (version, EULA line):

| Windows | Mac |
|---|---|
| `cd terraform`<br>`copy example.tfvars terraform.tfvars`<br>`notepad terraform.tfvars` | `cd terraform`<br>`cp example.tfvars terraform.tfvars`<br>`open -e terraform.tfvars` |

Then, the same on both:

```bash
tofu init
tofu plan      # READ THIS. It lists every resource it will create.
tofu apply
```

`minecraft_version` must match the version your world was last opened in, **or newer**.
Opening a world in an older version can corrupt it.

The server won't start until you set `accept_minecraft_eula = true`. Read the
[EULA](https://aka.ms/MinecraftEULA) first. Accepting it is your decision, so it's not
set by default.

First boot takes ~3 minutes (installs Java, downloads the server). Watch it:

Open a **server shell** (from the `terraform` folder):

| Windows | Mac |
|---|---|
| `Invoke-Expression (tofu output -raw shell)` | `eval "$(tofu output -raw shell)"` |

Then, in the server shell:

```bash
sudo tail -f /var/log/minecraft-setup.log      # cloud-init
sudo journalctl -u minecraft -f                # the server itself
```

## Bring your world over

On your PC, the world is a folder in `%APPDATA%\.minecraft\saves\` (Windows) or
`~/Library/Application Support/minecraft/saves/` (Mac). Close Minecraft first, then:

1. Zip the world folder itself, the one with `level.dat` inside:

   | Windows | Mac |
   |---|---|
   | `tar -a -c -f "$HOME\Desktop\MyWorld.zip" -C "$env:APPDATA\.minecraft\saves" "My World"` | `cd ~/Library/Application\ Support/minecraft/saves`<br>`zip -r ~/Desktop/MyWorld.zip "My World"` |

2. Upload it (from the `terraform` folder):

   | Windows | Mac |
   |---|---|
   | `aws s3 cp "$HOME\Desktop\MyWorld.zip" "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft` | `aws s3 cp ~/Desktop/MyWorld.zip "s3://$(tofu output -raw backup_bucket)/import/" --profile minecraft` |

3. In the server shell:
   ```bash
   sudo import-world.sh MyWorld.zip
   ```

The old world is backed up by the stop, then kept beside the new one as `*.before-import.*`.

## Day to day

| I want to… | Do this |
|---|---|
| Start it | `/start` in Discord ([Part 2](docs/2-discord-bot.md)), or `aws ec2 start-instances --instance-ids "$(tofu output -raw instance_id)" --profile minecraft` (Windows and Mac) |
| Find the address | `tofu output address`. After [Part 1](docs/1-static-ip.md) it never changes. |
| Whitelist a friend | Server shell: `sudo mc whitelist add Name` (or in-game as op: `/whitelist add Name`) |
| Make yourself op | Server shell: `sudo mc op YourName` |
| Who's online? | Server shell: `sudo mc list` |
| Stop it now | Just leave. It stops itself 15 min after the last player does. |
| Switch world or server | In the game: **Esc** → **Worlds** ([Part 5](docs/5-world-menu.md)). Or server shell: `sudo mc-world list`, then `sudo mc-world use oneblock` ([Part 3](docs/3-multiple-worlds.md), [Part 4](docs/4-modded-oneblock.md)) |
| Back up now | Server shell: `sudo mc-backup.sh` |
| Restore | Download a `backups/*.tar.gz` from S3, stop the service, untar into `/srv/minecraft`, start. **Test this once before you need it.** |

## Your roadmap

In rough order. Each is a real skill, not busywork.

1. **Discord `/start`.** Done: [guide](docs/2-discord-bot.md).
2. **Stable address.** Done: [guide](docs/1-static-ip.md).
3. **Remote Terraform state.** Your state file is on your laptop. Move it to an S3
   backend with locking, so two people can run `apply` without corrupting it.
4. **CloudWatch.** Alarm on the instance running for more than 6 hours, and send
   server logs to CloudWatch Logs.
5. **GitHub Actions + OIDC.** `tofu plan` on every pull request, with **no stored AWS keys**.
   GitHub proves its identity to AWS directly.
6. **Performance.** Try Paper (`server_jar_url`), Aikar's JVM flags, and the `spark`
   profiler. Measure before and after.
7. **Break it on purpose.** `tofu destroy` everything except the world disk, then rebuild.
   Restore from a backup onto a fresh disk. You're done when both feel boring.

## Cost

About $0.18/h while running (m7g.xlarge), about $6/mo when stopped (disks, and the
fixed address from Part 1), and pennies for S3. Playing 20–60 h a month comes to **$10–17**.
`m7g.large` halves the hourly price and is plenty for vanilla.
