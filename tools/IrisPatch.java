// Neptune Shader
// woldan wno91x xafterman xaeonn
// Copyright 2026. All rights reserved.

import java.lang.reflect.Proxy;
import java.nio.file.*;
import java.util.*;
import it.unimi.dsi.fastutil.objects.Object2ObjectOpenHashMap;
import net.irisshaders.iris.Iris;
import net.irisshaders.iris.config.IrisConfig;
import net.irisshaders.iris.gl.blending.*;
import net.irisshaders.iris.gl.state.ShaderAttributeInputs;
import net.irisshaders.iris.pipeline.programs.ShaderKey;
import net.irisshaders.iris.pipeline.transform.*;
import net.irisshaders.iris.shaderpack.loading.ProgramId;
import net.irisshaders.iris.shaderpack.preprocessor.JcppProcessor;
import net.irisshaders.iris.shaderpack.texture.TextureStage;

// Sends every program through the patcher of the installed Iris, started by iris.py
public class IrisPatch {
    static Path in, out;
    static int done, failed;

    interface Job {
        Map<PatchShaderType, String> run() throws Exception;
    }

    static String source(String world, String file) throws Exception {
        return JcppProcessor.glslPreprocessSource(Files.readString(in.resolve(world).resolve(file)), new ArrayList<>());
    }

    // Only a few programs have a geometry shader
    static String geometry(String world, String name) throws Exception {
        return Files.exists(in.resolve(world).resolve(name + ".gsh")) ? source(world, name + ".gsh") : null;
    }

    static void patch(String world, String name, Job job) {
        try {
            Map<PatchShaderType, String> result = job.run();
            Path folder = Files.createDirectories(out.resolve(world));
            Files.writeString(folder.resolve(name + ".vsh"), result.get(PatchShaderType.VERTEX));
            if (result.get(PatchShaderType.GEOMETRY) != null) {
                Files.writeString(folder.resolve(name + ".gsh"), result.get(PatchShaderType.GEOMETRY));
            }
            Files.writeString(folder.resolve(name + ".fsh"), result.get(PatchShaderType.FRAGMENT));
            done++;
        } catch (Throwable error) {
            while (error.getCause() != null) {
                error = error.getCause();
            }
            failed++;
            System.out.println("PATCH " + world + "/" + name + ": " + error);
        }
    }

    static void patchCompute(String world, String name) {
        try {
            String result = TransformPatcher.patchCompute(name, source(world, name + ".csh"), TextureStage.SHADOWCOMP, new Object2ObjectOpenHashMap<>());
            Files.writeString(Files.createDirectories(out.resolve(world)).resolve(name + ".csh"), result);
            done++;
        } catch (Throwable error) {
            failed++;
            System.out.println("PATCH " + world + "/" + name + ": " + error);
        }
    }

    // Iris expects a running game, the two objects it asks for are enough
    static void prepare() throws Exception {
        Class<?> launcher = Class.forName("net.fabricmc.loader.impl.launch.FabricLauncher");
        var field = Class.forName("net.fabricmc.loader.impl.launch.FabricLauncherBase").getDeclaredField("launcher");
        field.setAccessible(true);
        field.set(null, Proxy.newProxyInstance(IrisPatch.class.getClassLoader(), new Class<?>[]{launcher}, (self, method, values) ->
            method.getReturnType() == boolean.class ? (Object) false : method.getReturnType() == String.class ? "intermediary" : null));
        field = Iris.class.getDeclaredField("irisConfig");
        field.setAccessible(true);
        field.set(null, new IrisConfig(Path.of("iris.properties"), Path.of("excluded.json")));
    }

    public static void main(String[] args) throws Exception {
        prepare();
        in = Path.of(args[0]);
        out = Path.of(args[1]);
        for (String world : args[2].split(",")) {
            Set<String> names = new TreeSet<>();
            try (var files = Files.list(in.resolve(world))) {
                files.map(p -> p.getFileName().toString()).filter(f -> f.endsWith(".fsh")).forEach(f -> names.add(f.replace(".fsh", "")));
            }
            for (ShaderKey key : ShaderKey.values()) {
                ProgramId id = key.getProgram();
                while (id != null && !names.contains(id.getSourceName())) {
                    id = id.getFallback().orElse(null);
                }
                if (id == null) {
                    continue;
                }
                String name = id.getSourceName(), kind = key.name();
                boolean lines = kind.contains("LINES");
                var inputs = new ShaderAttributeInputs(key.getVertexFormat(), false, lines, kind.contains("GLINT"),
                    kind.contains("TEXT"), false);
                patch(world, name + "-" + kind.toLowerCase(Locale.ROOT).replace('_', '-'), () -> TransformPatcher.patchVanilla(kind,
                    source(world, name + ".vsh"), geometry(world, name), null, null, source(world, name + ".fsh"), key.getAlphaTest(), lines, false, inputs,
                    new Object2ObjectOpenHashMap<>()));
            }
            if (Files.exists(in.resolve(world).resolve("shadowcomp.csh"))) {
                patchCompute(world, "shadowcomp");
            }
            for (String name : names) {
                if (name.matches("(composite|deferred)\\d*|final")) {
                    TextureStage stage = name.startsWith("deferred") ? TextureStage.DEFERRED : TextureStage.COMPOSITE_AND_FINAL;
                    patch(world, name, () -> TransformPatcher.patchComposite(name, source(world, name + ".vsh"), null,
                        source(world, name + ".fsh"), stage, new Object2ObjectOpenHashMap<>()));
                } else if (name.equals("dh_generic")) {
                    patch(world, name, () -> TransformPatcher.patchDHGeneric(name, source(world, name + ".vsh"), null, null, null,
                        source(world, name + ".fsh"), new Object2ObjectOpenHashMap<>()));
                } else if (name.startsWith("dh_")) {
                    patch(world, name, () -> TransformPatcher.patchDHTerrain(name, source(world, name + ".vsh"), null, null, null,
                        source(world, name + ".fsh"), new Object2ObjectOpenHashMap<>()));
                } else if (name.matches("gbuffers_(terrain|water)|shadow")) {
                    for (AlphaTest test : new AlphaTest[]{AlphaTests.OFF, AlphaTests.ONE_TENTH_ALPHA}) {
                        String title = name + (test == AlphaTests.OFF ? "-sodium" : "-sodium-cutout");
                        patch(world, title, () -> TransformPatcher.patchSodium(name, source(world, name + ".vsh"), null, null, null,
                            source(world, name + ".fsh"), test, new Object2ObjectOpenHashMap<>()));
                    }
                }
            }
        }
        System.out.println(done + " patched, " + failed + " failed");
        System.exit(0);
    }
}
