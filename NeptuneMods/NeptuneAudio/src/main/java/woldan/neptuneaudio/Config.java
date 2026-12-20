/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import com.google.gson.GsonBuilder;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParseException;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.FileTime;
import java.util.Properties;
import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.util.Mth;

/** Settings from config/neptune_audio.json. A change of the file works in the running game, no restart needed. */
public final class Config {
    /** Features that can be switched off one by one. */
    public enum Toggle {
        IMPACTS("impacts"),
        DIVE("dive"),
        ACOUSTICS("acoustics"),
        FIRE("fire"),
        FLINT("flint"),
        SEA("sea"),
        FOOTPRINTS("footprints"),
        PORTAL("portal"),
        DAMAGE("damage");

        final String key;
        private volatile boolean on = true;

        Toggle(String key) {
            this.key = key;
        }

        public boolean on() {
            return on;
        }

        void set(boolean value) {
            on = value;
        }
    }

    /** Numbers with their range. */
    public enum Dial {
        IMPACTS("impactVolume", 0.0F, 2.0F, 1.0F),
        FIRE("fireVolume", 0.0F, 2.0F, 1.0F),
        SEA("seaVolume", 0.0F, 2.0F, 1.0F),
        PORTAL("portalVolume", 0.0F, 2.0F, 1.0F),
        DAMAGE("damageVolume", 0.0F, 2.0F, 1.0F),
        WATER("waterStrength", 0.0F, 1.0F, 1.0F),
        PRINTS("footprintSeconds", 5.0F, 60.0F, 15.0F);

        final String key;
        final float min;
        final float max;
        private final float usual;
        private volatile float value;

        Dial(String key, float min, float max, float usual) {
            this.key = key;
            this.min = min;
            this.max = max;
            this.usual = usual;
            this.value = usual;
        }

        public float get() {
            return value;
        }

        void set(float next) {
            value = Float.isFinite(next) ? Mth.clamp(next, min, max) : usual;
        }
    }

    private static final int CHECK_TICKS = 40;
    private static final Path FOLDER = FabricLoader.getInstance().getConfigDir();
    private static final Path FILE = FOLDER.resolve("neptune_audio.json");
    private static FileTime seen;
    private static int ticks;

    private Config() {
    }

    static void load() {
        if (Files.notExists(FILE)) {
            takeOver();
            save();
        } else {
            read();
        }
    }

    /** Reads the file again as soon as an editor saved it. */
    static void tick() {
        if (++ticks % CHECK_TICKS == 0 && Files.exists(FILE) && !changed().equals(seen)) {
            read();
            NeptuneAudio.LOG.info("Read {} again", FILE.getFileName());
        }
    }

    static void save() {
        JsonObject json = new JsonObject();
        json.addProperty("author", "woldan wno91x xafterman xaeonn");
        for (Toggle toggle : Toggle.values()) {
            json.addProperty(toggle.key, toggle.on);
        }
        for (Dial dial : Dial.values()) {
            // Through the text, 0.7 would turn into 0.699999988079071 otherwise
            json.addProperty(dial.key, Double.valueOf(Float.toString(dial.value)));
        }
        try {
            Files.createDirectories(FOLDER);
            Files.writeString(FILE, new GsonBuilder().setPrettyPrinting().create().toJson(json) + "\n");
        } catch (IOException e) {
            NeptuneAudio.LOG.warn("Could not write {}", FILE, e);
        }
        seen = changed();
    }

    private static void read() {
        seen = changed();
        boolean complete = true;
        try (Reader in = Files.newBufferedReader(FILE)) {
            JsonObject json = JsonParser.parseReader(in).getAsJsonObject();
            for (Toggle toggle : Toggle.values()) {
                JsonElement value = json.get(toggle.key);
                complete &= value != null;
                toggle.set(value == null || !"false".equalsIgnoreCase(value.getAsString()));
            }
            for (Dial dial : Dial.values()) {
                JsonElement value = json.get(dial.key);
                complete &= value != null;
                dial.set(value == null ? dial.usual : value.getAsFloat());
            }
        } catch (IOException | JsonParseException | IllegalStateException | UnsupportedOperationException
                | NumberFormatException e) {
            // The file stays as it is, so nobody loses settings to a missing comma
            NeptuneAudio.LOG.warn("{} has a mistake: {}", FILE, e.getMessage());
            return;
        }
        if (!complete) {
            save();
        }
    }

    private static FileTime changed() {
        try {
            return Files.getLastModifiedTime(FILE);
        } catch (IOException e) {
            return FileTime.fromMillis(0L);
        }
    }

    // Version 1.0.0 kept its four settings in another file
    private static void takeOver() {
        Path old = FOLDER.resolve(NeptuneAudio.ID + ".properties");
        if (Files.notExists(old)) {
            return;
        }
        Properties p = new Properties();
        try (Reader in = Files.newBufferedReader(old)) {
            p.load(in);
            Toggle.IMPACTS.set(!"false".equalsIgnoreCase(p.getProperty("impacts", "true").trim()));
            Toggle.ACOUSTICS.set(!"false".equalsIgnoreCase(p.getProperty("acoustics", "true").trim()));
            Dial.IMPACTS.set(Float.parseFloat(p.getProperty("impactvolume", "1.0").trim()));
            Dial.WATER.set(Float.parseFloat(p.getProperty("strength", "1.0").trim()));
        } catch (IOException | IllegalArgumentException e) {
            NeptuneAudio.LOG.warn("Could not take over {}", old, e);
        }
    }
}
