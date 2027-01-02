# Part 8: Press Play, and the server wakes up

**The problem:** the server turns itself off when nobody plays. Open Minecraft, try to join, and
you get *"connection timed out"*. Nothing is broken. It's asleep, and nobody woke it.

**The fix:** a **launch hook**, a command the Modrinth App runs every time you press **Play**.
Ours turns the server on while Minecraft loads.

> **Every Modrinth profile has its own hook.** When you make a new profile, for example for a new
> Minecraft version, do Steps 2 and 3 again. We forgot once, and wondered why our server was "offline".

**You need:** the [Modrinth App](https://modrinth.com/app), and a computer that's signed in to the
server's AWS account. Friends without that can use [`/start` in Discord](2-discord-bot.md).

## Step 1: Get your command

| Windows | Mac |
|---|---|
| In the `terraform` folder, run `tofu output -raw instance_id`. Put the result in place of `i-xxxx` in the command below. | Set up [the `mcserver` shortcut](6-new-world.md#a-shortcut-for-the-mac) first. Then run `echo ~/bin/mcserver wake` and copy the line it prints. |

The Windows command, all on one line:

```
cmd /c "aws ec2 start-instances --instance-ids i-xxxx --profile minecraft --region ca-central-1 --no-cli-pager & exit 0"
```

*Why the `exit 0`?* If a hook fails, Modrinth doesn't open the game. This way Minecraft always
opens, even when you're offline. `mcserver wake` does the same by itself.

✅ **Check:** on a Mac, your line starts with `/Users/`, not `~`. Modrinth doesn't understand `~`.

## Step 2: Put it in your profile

Same on Windows and Mac. In the Modrinth App:

1. Open the profile you play on the server with.
2. Open its **settings** (the gear), then **Launch hooks**.
3. If it says it's using the app's defaults, click **Customize**.
4. Paste your command into **Pre-launch**. Leave the other two boxes empty.

✅ **Check:** close the settings and open them again. Your command is still there.

## Step 3: Try it

Wait until the server is off, then press **Play**. Give the server a minute or two, then join.

✅ **Check:** you're in. If you were too quick and it timed out, just try again.

## If it doesn't wake up

| What to check | How |
|---|---|
| Does *this* profile have the hook? | Step 2. It's the usual reason. |
| Are you still signed in to AWS? | Windows and Mac: `aws sts get-caller-identity --profile minecraft`. If that fails, sign in again, the way you did when you [set up](7-from-scratch.md). |
| What did the hook say? | Mac: `cat ~/Library/Logs/mcserver-wake.log`. Windows: paste the command into a Command Prompt and read the answer. |

## Good to know

- **It wakes the server on every Play**, even if you then play alone. It turns itself off again
  after 15 empty minutes, which costs about 5 cents.
- **We use the Mac version ourselves.** The Windows command hasn't been tried on a real PC yet.

## Ideas for later

- **One hook for every profile.** The app's own settings have default launch hooks too. What would
  that cost you, if you mostly play alone?
- **A notification when the server is ready**, so you don't have to guess. Where would it go?
