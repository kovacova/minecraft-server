import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.mojang.brigadier.arguments.StringArgumentType;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import net.fabricmc.api.DedicatedServerModInitializer;
import net.fabricmc.fabric.api.command.v2.CommandRegistrationCallback;
import net.fabricmc.fabric.api.event.lifecycle.v1.ServerLifecycleEvents;
import net.fabricmc.fabric.api.event.lifecycle.v1.ServerTickEvents;
import net.fabricmc.fabric.api.event.registry.DynamicRegistrySetupCallback;
import net.fabricmc.fabric.api.networking.v1.ServerPlayConnectionEvents;
import net.minecraft.ChatFormatting;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import net.minecraft.commands.arguments.StringArgument;
import net.minecraft.core.Holder;
import net.minecraft.core.Registry;
import net.minecraft.core.registries.Registries;
import net.minecraft.network.chat.ClickEvent;
import net.minecraft.network.chat.Component;
import net.minecraft.network.protocol.game.ClientboundSetSubtitleTextPacket;
import net.minecraft.network.protocol.game.ClientboundSetTitleTextPacket;
import net.minecraft.network.protocol.game.ClientboundSetTitlesAnimationPacket;
import net.minecraft.resources.Identifier;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.dialog.ActionButton;
import net.minecraft.server.dialog.CommonButtonData;
import net.minecraft.server.dialog.CommonDialogData;
import net.minecraft.server.dialog.ConfirmationDialog;
import net.minecraft.server.dialog.Dialog;
import net.minecraft.server.dialog.DialogAction;
import net.minecraft.server.dialog.MultiActionDialog;
import net.minecraft.server.dialog.NoticeDialog;
import net.minecraft.server.dialog.action.StaticAction;
import net.minecraft.server.dialog.body.PlainMessage;
import net.minecraft.server.level.ServerPlayer;

/**
 * The world menu: a button on the pause menu and the /worlds command. It runs on the
 * server only; players need nothing installed, because dialogs are part of Minecraft.
 *
 * It can't switch worlds itself. After the countdown it writes the chosen world's id
 * into a file, and mc-switch (outside the game) does the rest. `mc-switch add` builds it.
 */
public class WorldSwitcher implements DedicatedServerModInitializer {
    static final Path ROOT = Path.of("/srv/minecraft");
    static final Path LIST = ROOT.resolve(".world-menu.json");
    static final Path RUN = Path.of("/run/mc-switch");
    static final Path REQUEST = RUN.resolve("request/world");
    static final int COUNTDOWN_SECONDS = 10;
    static final int PICKUP_SECONDS = 15;

    record World(String id, String label, boolean live) {}

    private World chosen;      // set from the click until the switch is over
    private int ticks;         // since the click

    @Override
    public void onInitializeServer() {
        // The pause-menu button opens this dialog. (The tag inside the jar puts it there.)
        DynamicRegistrySetupCallback.EVENT.register(view -> view.getOptional(Registries.DIALOG).ifPresent(
            dialogs -> Registry.register(dialogs, Identifier.fromNamespaceAndPath("world-switcher", "worlds"), menu())));

        CommandRegistrationCallback.EVENT.register((dispatcher, context, selection) -> dispatcher.register(
            Commands.literal("worlds")
                .executes(c -> show(c.getSource(), menu()))
                .then(Commands.literal("pick").then(Commands.argument("world", StringArgument.word())
                    .executes(c -> pick(c.getSource(), StringArgumentType.getString(c, "world"), false))))
                .then(Commands.literal("switch").then(Commands.argument("world", StringArgument.word())
                    .executes(c -> pick(c.getSource(), StringArgumentType.getString(c, "world"), true))))));

        ServerTickEvents.END_SERVER_TICK.register(this::tick);

        // The server is going down for a switch: say so, instead of "Server closed".
        ServerLifecycleEvents.SERVER_STOPPING.register(server -> {
            if (chosen == null || !Files.exists(RUN.resolve("busy"))) return;
            Component bye = Component.literal("Switching to " + chosen.label
                + ".\n\nCome back in about a minute, with the same server in your list.");
            for (ServerPlayer p : List.copyOf(server.getPlayerList().getPlayers())) p.connection.disconnect(bye);
        });

        // If a switch just went wrong, whoever joins gets to know.
        ServerPlayConnectionEvents.JOIN.register((handler, sender, server) -> {
            try {
                long age = System.currentTimeMillis() - Files.getLastModifiedTime(RUN.resolve("result")).toMillis();
                if (age > 10 * 60 * 1000) return;
                handler.player.sendSystemMessage(
                    Component.literal(Files.readString(RUN.resolve("result")).strip()).withStyle(ChatFormatting.YELLOW));
            } catch (IOException none) { /* it went fine */ }
        });
    }

    // ---- who and what

    static JsonObject list() {
        try {
            return JsonParser.parseString(Files.readString(LIST)).getAsJsonObject();
        } catch (IOException | RuntimeException e) {
            return JsonParser.parseString("{\"worlds\":[],\"allowed\":{}}").getAsJsonObject();
        }
    }

    static List<World> worlds() {
        String server = "main";
        String level = "world";
        try {
            server = Files.readString(ROOT.resolve(".live-server")).strip();
        } catch (IOException e) { /* never switched: main */ }
        try {
            for (String line : Files.readAllLines(Path.of("server.properties")))
                if (line.startsWith("level-name=")) level = line.substring("level-name=".length());
        } catch (IOException e) { /* keep the default */ }
        List<World> worlds = new ArrayList<>();
        for (var entry : list().getAsJsonArray("worlds")) {
            JsonObject w = entry.getAsJsonObject();
            worlds.add(new World(w.get("id").getAsString(), w.get("label").getAsString(),
                w.get("server").getAsString().equals(server) && w.get("world").getAsString().equals(level)));
        }
        return worlds;
    }

    static boolean allowed(CommandSourceStack source) {
        return byHand(source) && list().getAsJsonObject("allowed").has(source.getPlayer().getUUID().toString());
    }

    /** A player did this themselves: not the console, and not someone else's /execute as. */
    static boolean byHand(CommandSourceStack source) {
        ServerPlayer player = source.getPlayer();
        if (player == null) return false;
        try {
            var typedBy = CommandSourceStack.class.getDeclaredField("source");
            typedBy.setAccessible(true);
            return typedBy.get(source) == player.commandSource();
        } catch (ReflectiveOperationException e) {
            return false;
        }
    }

    boolean switching() {
        return chosen != null || Files.exists(REQUEST) || Files.exists(RUN.resolve("busy"));
    }

    // ---- the steps

    int pick(CommandSourceStack source, String id, boolean confirmed) {
        World world = worlds().stream().filter(w -> w.id.equals(id)).findFirst().orElse(null);
        if (!allowed(source))
            return refuse(source, "You can't switch worlds", "Only the owner and the people they chose can do that.");
        if (world == null)
            return refuse(source, "No such world", "That world isn't in the menu.");
        if (world.live)
            return refuse(source, "You're already here", "Everyone is playing " + world.label + " right now.");
        if (switching())
            return refuse(source, "One moment", "A switch is already going on.");
        if (!confirmed)
            return show(source, confirm(world));

        chosen = world;
        ticks = 0;
        source.getServer().getPlayerList().broadcastSystemMessage(Component.literal(
            source.getTextName() + " is switching the server to " + world.label + ". Everyone will be disconnected in "
            + COUNTDOWN_SECONDS + " seconds, and can come back about a minute later.").withStyle(ChatFormatting.GOLD), false);
        return 1;
    }

    void tick(MinecraftServer server) {
        if (chosen == null || ticks++ % 20 != 0) return;
        int left = COUNTDOWN_SECONDS - ticks / 20;
        if (left > 0) {
            // Middle of the screen: the small text under an empty title.
            var players = server.getPlayerList();
            players.broadcastAll(new ClientboundSetTitlesAnimationPacket(0, 30, 0));
            players.broadcastAll(new ClientboundSetSubtitleTextPacket(Component.literal(
                "Switching to " + chosen.label + " in " + left).withStyle(ChatFormatting.GOLD)));
            players.broadcastAll(new ClientboundSetTitleTextPacket(Component.empty()));
        } else if (left == 0) {
            try {
                Path draft = REQUEST.resolveSibling("draft");
                Files.writeString(draft, chosen.id);
                Files.move(draft, REQUEST, StandardCopyOption.ATOMIC_MOVE);
            } catch (IOException e) {
                giveUp(server);
            }
        } else if (Files.exists(REQUEST) && left < -PICKUP_SECONDS) {
            giveUp(server);        // nothing outside the game picked it up
        } else if (!Files.exists(REQUEST) && !Files.exists(RUN.resolve("busy"))) {
            chosen = null;         // turned down before stopping; mc-switch told everyone why
        }
    }

    void giveUp(MinecraftServer server) {
        chosen = null;
        try {
            Files.deleteIfExists(REQUEST);
        } catch (IOException e) { /* the message below is what matters */ }
        server.getPlayerList().broadcastSystemMessage(Component.literal(
            "The switch didn't start, so nothing was changed.").withStyle(ChatFormatting.YELLOW), false);
    }

    // ---- the screens

    static int show(CommandSourceStack source, Dialog dialog) {
        if (!byHand(source)) return 0;
        source.getPlayer().openDialog(Holder.direct(dialog));
        return 1;
    }

    static int refuse(CommandSourceStack source, String title, String why) {
        source.sendFailure(Component.literal(why));
        show(source, new NoticeDialog(page(title, why), new ActionButton(label("OK"), Optional.empty())));
        return 0;
    }

    static Dialog menu() {
        List<World> worlds = worlds();
        String live = worlds.stream().filter(w -> w.live).map(World::label).findFirst().orElse("a world that isn't in this menu");
        List<ActionButton> buttons = new ArrayList<>();
        for (World w : worlds)
            buttons.add(button(w.live ? w.label + " (playing now)" : w.label, "/worlds pick " + w.id));
        if (buttons.isEmpty())
            return new NoticeDialog(page("Worlds", "There are no worlds in this menu yet."),
                new ActionButton(label("OK"), Optional.empty()));
        return new MultiActionDialog(page("Worlds", "You're playing " + live + ". Pick a world to switch to."),
            buttons, Optional.of(new ActionButton(label("Back"), Optional.empty())), 1);
    }

    static Dialog confirm(World world) {
        return new ConfirmationDialog(page("Switch to " + world.label + "?",
                "Everyone will be disconnected for about a minute.\n\nThis world is saved and backed up first. "
                + "Its items and progress stay here, and " + world.label + " has its own."),
            button("Switch world", "/worlds switch " + world.id),
            new ActionButton(label("Cancel"), Optional.empty()));
    }

    static CommonDialogData page(String title, String text) {
        return new CommonDialogData(Component.literal(title), Optional.empty(), true, false, DialogAction.CLOSE,
            List.of(new PlainMessage(Component.literal(text), 300)), List.of());
    }

    static CommonButtonData label(String text) {
        return new CommonButtonData(Component.literal(text), 200);
    }

    static ActionButton button(String text, String command) {
        return new ActionButton(label(text), Optional.of(new StaticAction(new ClickEvent.RunCommand(command))));
    }
}
