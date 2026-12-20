/*
 * Neptune Shader
 * woldan wno91x xafterman xaeonn
 * Copyright 2026. All rights reserved.
 */
package woldan.neptuneaudio;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Properties;
import net.fabricmc.loader.api.FabricLoader;
import net.minecraft.util.Mth;

/** Settings from config/neptuneaudio.properties, read once when the game starts. */
public final class Config {
    public static boolean impacts = true;
    public static float impactVolume = 1.0F;
    public static boolean acoustics = true;
    public static float strength = 1.0F;

    private static final String DEFAULTS = """
            # NeptuneAudio by woldan wno91x xafterman xaeonn
            # Restart the game after a change.

            # Sounds of items, blocks and projectiles that fall into water
            impacts=true
            # 0.0 to 2.0
            impactvolume=1.0

            # Water muffles sounds. With Sound Physics Remastered this only tunes the filter of that mod.
            acoustics=true
            # 0.0 to 1.0
            strength=1.0
            """;

    private Config() {
    }

    static void load() {
        Path file = FabricLoader.getInstance().getConfigDir().resolve(NeptuneAudio.ID + ".properties");
        try {
            if (Files.notExists(file)) {
                Files.createDirectories(file.getParent());
                Files.writeString(file, DEFAULTS);
            }
            Properties p = new Properties();
            try (Reader in = Files.newBufferedReader(file)) {
                p.load(in);
            }
            impacts = !"false".equalsIgnoreCase(p.getProperty("impacts", "true").trim());
            acoustics = !"false".equalsIgnoreCase(p.getProperty("acoustics", "true").trim());
            impactVolume = number(p, "impactvolume", 2.0F);
            strength = number(p, "strength", 1.0F);
        } catch (IOException | IllegalArgumentException e) {
            NeptuneAudio.LOG.warn("Could not read {}, using the defaults", file, e);
        }
    }

    private static float number(Properties p, String key, float max) {
        try {
            float value = Float.parseFloat(p.getProperty(key, "1.0").trim());
            return Float.isFinite(value) ? Mth.clamp(value, 0.0F, max) : 1.0F;
        } catch (NumberFormatException e) {
            NeptuneAudio.LOG.warn("{} is not a number in the config, using 1.0", key);
            return 1.0F;
        }
    }
}
