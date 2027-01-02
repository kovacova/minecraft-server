# Part 7: Rebuild this from scratch

**The goal:** your own copy of this server, with the same four Block Party worlds, starting
from nothing. You don't need anything from the original owner.

**What you get:** *fresh* worlds with the same starting point. **Not** the things people built:
those aren't on GitHub. To play a world someone already played, ask them for its zip and see
[the last section](#got-a-zip-of-a-played-world).

**Time:** about an hour, half of it waiting. **Cost:** about $6 a month even if nobody plays
(the fixed address and the disks), plus about $0.18 for each hour it's on. In US dollars.

**You need:** a Windows PC or a Mac, a payment card for Amazon, and Minecraft Java.

---

## Step 1: Keep your own copy of this repo

On GitHub, press **Fork** (top right). If this one ever disappears, you still have yours.

✅ **Check:** there's a `minecraft-server` under your own name.

> The commands below download from the original. If it's gone, put your GitHub name where they say
> `kovacova`, also inside `server/new-world.sh`.

## Step 2: Open an AWS account

1. Go to **https://aws.amazon.com** → **Create account**. If it asks for a plan, choose
   **Paid**. The free plan only runs small servers, and this one is too big for it.
2. Turn on two-step sign-in: your name (top right) → **Security credentials** → **Assign MFA device**.
3. Set a budget alert: search **Budgets** → **Create budget** → **Monthly cost budget**
   → `10` dollars and your email. It warns you, it doesn't stop anything.
4. Check you may run a server this size: set the region (top right) to **Canada (Central)**, then
   **Service Quotas** → **Amazon EC2** → *Running On-Demand Standard instances*. It must be **4 or
   more**. New accounts sometimes start lower. If so, press **Request increase**, ask for `8`, and
   wait for the email.

✅ **Check:** that number is 4 or more.

## Step 3: Install the tools

| Windows (PowerShell) | Mac (Terminal, needs [Homebrew](https://brew.sh)) |
|---|---|
| `winget install Amazon.AWSCLI OpenTofu.Tofu Git.Git Amazon.SessionManagerPlugin` | `brew install awscli opentofu git`<br>`brew install --cask session-manager-plugin` |

**Open a new window**, then sign in (same on Windows and Mac). For the region, type `ca-central-1`:

```bash
aws login --profile minecraft
aws sts get-caller-identity --profile minecraft
```

✅ **Check:** the second one prints your account number. Keep that number to yourself.

> The README uses `aws configure sso` here. That's for its owner's setup. You want `aws login`.

## Step 4: Build the server

Same on Windows and Mac:

```bash
git clone https://github.com/kovacova/minecraft-server.git
cd minecraft-server/terraform
```

Make your settings file and open it:

| Windows | Mac |
|---|---|
| `copy example.tfvars terraform.tfvars`<br>`notepad terraform.tfvars` | `cp example.tfvars terraform.tfvars`<br>`open -e terraform.tfvars` |

Read the [Minecraft EULA](https://aka.ms/MinecraftEULA). If you agree, remove the `# ` in front of
`accept_minecraft_eula`. Save, then:

```bash
tofu init
tofu apply
```

Read the list, then type `yes`.

✅ **Check:** *"Apply complete!"*, and `tofu output address` shows your server's address.

> **Keep this folder.** The `terraform.tfstate` file in it is how OpenTofu remembers what it built.

## Step 5: Let yourself in

Wait 5 minutes for the first start. Then open a **server shell**, from the `terraform` folder:

| Windows | Mac |
|---|---|
| `Invoke-Expression (tofu output -raw shell)` | `eval "$(tofu output -raw shell)"` |

From here on, everything is typed **in the server shell**, so it's the same for everyone. Use your
own Minecraft name:

```bash
sudo mc whitelist add YourMinecraftName
```

✅ **Check:** it says you were added.

> **The server turns itself off after 15 minutes without players.** If the shell closes, that's why.
> Turn it back on from the `terraform` folder:
> `aws ec2 start-instances --instance-ids "$(tofu output -raw instance_id)" --profile minecraft`
> To avoid it, join the server in Minecraft now (**26.4.1**, the address from Step 4) and stay in while
> you work. After Step 6 you're disconnected once, so join again.

## Step 6: Add the server that runs OneBlock and SkyBlock

One line at a time:

```bash
cd /tmp
curl -fsSLO https://raw.githubusercontent.com/kovacova/minecraft-server/main/packs/block-party-server.mrpack
. /etc/minecraft.env
aws s3 cp block-party-server.mrpack "s3://$BACKUP_BUCKET/import/"
sudo env BACKUP_BUCKET="$BACKUP_BUCKET" mc-world add-modpack oneblock block-party-server.mrpack
sudo mc-world use oneblock
```

✅ **Check:** after a minute or two, `sudo mc list` answers. This also made an ordinary world
called `world`. Ignore it.

## Step 7: Make the four worlds

Run these one at a time. Each takes a few minutes. The numbers are the seeds of our worlds, so
yours start in the same place. Leave out `--seed` and its number for a random one.

⭐ **The first one is [the New Year's world](../README.md#-the-new-years-world)**, the one we played on
31 December 2026. If you only make one, make that one.

```bash
curl -fsSLO https://raw.githubusercontent.com/kovacova/minecraft-server/main/server/new-world.sh
sudo bash new-world.sh oneblock "Block Party OneBlock" --seed 8854189162732103018
sudo bash new-world.sh oneblock "Block Party OneBlock Hardcore" --hardcore --seed -2103365044454978354
sudo bash new-world.sh skyblock "Block Party SkyBlock" --seed -1419328370222917371
sudo bash new-world.sh skyblock "Block Party SkyBlock Hardcore" --hardcore --seed -6588753661237912162
```

✅ **Check:** each one ends with `is ready`. *"Minecraft got stuck, trying again"* is normal.

## Step 8: Put them in the in-game menu, and play

```bash
sudo mc-switch add "Block Party (OneBlock)" oneblock "Block Party OneBlock"
sudo mc-switch add "Block Party (OneBlock, Hardcore)" oneblock "Block Party OneBlock Hardcore"
sudo mc-switch add "Block Party (SkyBlock)" oneblock "Block Party SkyBlock"
sudo mc-switch add "Block Party (SkyBlock, Hardcore)" oneblock "Block Party SkyBlock Hardcore"
sudo mc-switch allow YourMinecraftName
sudo mc-switch to "Block Party (OneBlock)"   # the New Year's one
```

In Minecraft **26.4.1**: **Multiplayer** → **Add Server** → the address from Step 4.

✅ **Check:** you're standing on one block in the void, and **Esc** → **Worlds** shows all four. 🎉

---

## Got a zip of a played world?

**To play it on your own computer:** unzip it into your `saves` folder. That's
`%APPDATA%\.minecraft\saves` on Windows and `~/Library/Application Support/minecraft/saves` on a
Mac. Open it with the Minecraft version it was last played in, or newer.

**To put it on your server:** give the zip a simple name like `party.zip` and upload it to the
`import/` folder of your `minecraft-backups-…` bucket ([Part 3, Step 2](3-multiple-worlds.md#step-2-upload-it)).
Then, in the server shell: `sudo import-world.sh party.zip oneblock`

## Good to know

- **In a few years, versions will have moved on.** This recipe pins 26.4.1 on purpose, so
  everything still fits together. Get it working like this first, then upgrade.
- **Set aside a world you love.** Automatic backups are deleted after 30 days.
- **Done with it for good?** Download your worlds first. `tofu destroy` refuses to delete the world
  disk, on purpose. To stop every cost, close the AWS account.

## Ideas for later

- **The Discord bot**, so friends can turn the server on: [Part 2](2-discord-bot.md).
- **A region closer to you.** `ca-central-1` is written in `terraform/main.tf`,
  `terraform/variables.tf` and `server/cloud-init.sh.tftpl`. What else would have to change?
- **A safer everyday sign-in.** You're using the account's main login. Look up "IAM Identity Center".

**Next:** [Part 8: Press Play, and the server wakes up](8-wake-on-play.md)
