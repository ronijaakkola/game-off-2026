# Web constraints

The game ships as a web build on itch.io, and **web wins** over visual ambition: when an effect doesn't work on the web, drop it. Read this before touching shaders, the environment, lighting, loading or audio.

Facts are for Godot 4.7.2. Sources are listed at the end.

## Renderer

The web runs only the **Compatibility** renderer (WebGL 2). There is no WebGPU, so no Forward+ or Mobile on the web. The whole project uses Compatibility, so the editor shows what players get.

**Works on the web, and builds the soft look:**

- Tonemap **AgX** (or Filmic). Adjustments and a 3D LUT for a pastel grade.
- Ambient light from the sky or a constant pastel colour.
- **SSAO**: only Radius and Intensity apply.
- **Glow**, simplified: Screen blend only, with a low threshold for soft bloom on emissives.
- **Frosted UI**: a `canvas_item` shader reading `hint_screen_texture, filter_linear` sees the screen behind it, and blurs it itself with a few samples round each pixel (`ui/screen_blur.gdshaderinc`, checked in Chromium). Never read it with `filter_linear_mipmap`: see Costs.
- **Depth and height fog**, with Sun Scatter.
- One shadowed DirectionalLight with soft PCF filtering, plus a few unshadowed omni lights. The limit is 8 omni and 8 spot lights per mesh.
- **Toon** diffuse in StandardMaterial3D, or a two-tone ramp worked out in `fragment()` of an `unshaded` shader (`shared/two_tone_light.gdshaderinc`). Not a custom `light()`: see Costs.
- Outlines with **Grow** on an unshaded next-pass material (Cull Front), or the Outline stencil mode. Both need smooth-shaded, connected meshes.
- **MSAA 3D**, the only edge antialiasing on the web.
- Baked **LightmapGI** renders, but baking needs a Vulkan, D3D12 or Metal GPU: bake in the editor on a dev machine. CI can't bake.

**Missing on the web:** volumetric fog and FogVolume (fake local mist with quad sprites), SSR, SSIL, SDFGI, VoxelGI, DOF, auto exposure, decals, debanding, FXAA/SMAA/TAA, textured area lights, the normal-roughness buffer (so no normal-based screen-space edges), compute shaders and CompositorEffects.

**Costs to plan for:**

- Each post effect (glow, SSAO, adjustments) adds a full-screen pass. Test on a laptop iGPU in a browser.
- **A `canvas_item` shader reading the screen with `filter_linear_mipmap` makes Godot blur the whole screen into a mipmap chain every frame**: a full-screen copy plus about six render passes at 1080p, for each CanvasLayer that shows such an item, however small ([`rasterizer_canvas_gles3.cpp#L429`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/rasterizer_canvas_gles3.cpp#L429), [`copy_effects.cpp#L253`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/effects/copy_effects.cpp#L253)). Without the mipmaps it is the copy alone. Players reported the game slow in Firefox with the mipmap glass and better without it; whether the copy alone is fast enough there is unmeasured.
- Fog and gradients band, because there is no debanding. Add dither or noise in materials.
- **A sky shader runs on every pixel the scene leaves bare, every frame, at full resolution**: Compatibility has no half or quarter resolution sky pass (`use_half_res_pass` compiles and does nothing, [`rasterizer_scene_gles3.cpp#L831`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/rasterizer_scene_gles3.cpp#L831)). Noise worked out there costs the most of anything on screen: the space sky's fog was 8 ms of the 17 ms a frame of sky alone took at 1152×648 (llvmpipe, a software renderer, 2026-11-22; unmeasured on a graphics card). So `SpaceSky` draws the fog layer once into a texture (`SpaceFogMap`) and the sky reads it; do the same for anything soft that only slides.
- **`set_shader_parameter()` sends the material's every uniform to the graphics card again that frame, even when the value is the one it holds** ([`material_storage.cpp#L2519`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/storage/material_storage.cpp#L2519)). A script that shows a value every frame sets it with `ShaderValues.show()` (`shared/shader_values.gd`), which skips a value that hasn't changed.
- **`Texture2D.get_image()` reads the texture's pixels back from the graphics card, every time it is called** ([`texture_storage.cpp#L1515`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/storage/texture_storage.cpp#L1515); the copy kept in memory is the editor's only), and the frame waits for them: Chromium logs it as `GPU stall due to ReadPixels`. `Input.set_custom_mouse_cursor()` given a texture calls it ([`display_server.cpp#L2009`](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/display/display_server.cpp#L2009)), which was four read-backs for every click, two as the dart shrank and two as it grew back. `Cursor` reads each image once at boot, 27 ms for all fifteen, and sets the cursor from the `Image`. Keep the `Image` of anything asked for more than once.
- Shaders compile the first time they're drawn, which stutters. Show every material for one frame while the screen is black after a scene change; `SceneFlow` does it under its loading card, one new material a frame. It draws what the scene starts hidden or off screen too, since neither draws by itself: the tutorial's zoom out stuttered as each hidden planet came into view. A material drawn for the first time compiles five programs: four for the ways an object can draw with it (alone or as many copies, in colour or as depth only), each for surroundings the game may never have, then the one the frame needs ([`shader_gles3.cpp#L703`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/shader_gles3.cpp#L703)). A 2D shader compiles once for each way it is drawn (rectangle, a panel's triangles, nine-patch), and a hidden `Control` never draws, so `SceneFlow` also draws a speck with each material the scene's controls hold, and one for each way they clip their children (`CanvasWarmUp`), drawn as triangles for a control with a flat style from its theme and as a rectangle otherwise; nothing covers a `StyleBoxTexture`'s nine-patch. Before it, the first call's notice compiled five programs as it showed. A 3D object whose mesh is still empty draws nothing, so its material compiled when it first showed, in play: a line built in code once there is a route, the bus's trail, a ring that fills as the drive charges. `SceneFlow` draws a small quad with every 3D material a node of the scene draws with or keeps in a variable of its script (`MaterialWarmUp`), one new material a frame as for the objects. A mesh a script builds (`ImmediateMesh`) counts as empty: it can be cleared before the frame that would draw it. The quad goes in the viewport of the node that holds the material, since a material compiles again for other surroundings: the portraits' own world has no sky to reflect, so a shader drawn in the main view compiles there once more. A viewport that isn't drawing draws once for it. A material that particles or a `MultiMeshInstance3D` hold shows on a quad drawn as they draw, as many copies, which compiles apart from a single one; smoke that isn't rising yet draws nothing either. So a node that makes its objects later keeps one of their materials in a variable from the start, as `CapsuleField` keeps the capsule's ping ring's and `PortraitStudio` the sweat drops' and the anger mark's; built-in materials set up alike share one shader, so one stands for all of them. Before it, the route line, the trip arc, the charge ring and the trail compiled 21 programs between them in the first minute of Level 1 (headless Chromium, 2026-11-27). What a scene adds later still compiles when it first shows, when nothing in the scene at its start draws or holds a material on the same shader: a 2D material set in code, a 3D material made as its object is. In Chrome on Windows (ANGLE on Direct3D 11, measured 2026-11-08), a first draw costs about 200 ms per material, and the solar system's first draw was 90 % of its load.
- **A frame of play is already small, so what is left is the fill** (Level 1, headless Chromium, 2026-11-28). It is one 3D pass at 4× MSAA and its resolve, the portraits' strip (1536×128 at 4× MSAA, only while a portrait shows), the 36×20 copy of the screen the frosted panels blur, and the UI: about 75 draw calls and 18 framebuffer binds. Scripts' `_process` takes about 1.3 ms a frame in every star system (desktop, no window, the scripted player of `tools/balance.py`), spread over some 40 scripts, the largest `solar_system.gd` at 0.17 ms. Over the first 80 s of play, and through the first call, no shader compiles and no pixels are read back, and the longest frame's work is 27 ms against 6 ms for most. A software renderer can't time the graphics card: how the 3D pass scales with the window on a real one is the open cost.
- **`rendering/driver/depth_prepass/enable` changes nothing here.** Off, Level 1's load links the same 130 programs and a frame of play makes the same draw calls (headless Chromium, 2026-11-28).
- **A light reaching a mesh, or leaving it, compiles another variant of every shader the mesh draws with**, `unshaded` ones too: Compatibility builds a variant for each set of light kinds that touch a mesh. Every material in the game is `unshaded` and lit in `fragment()` from a `light_source` uniform, so the game's scenes hold no `Light3D`. A light added for a lit material brings this back wherever its range ends.
- **A custom `light()` function costs about 1.5 s to compile**, even one that only adds a constant, against about 0.2 s for the same shader `unshaded` (measured as above). Light in `fragment()` instead, as `shared/two_tone_light.gdshaderinc` does. In `light()`, Compatibility also used `source_color` uniforms as stored, without the sRGB to linear conversion `fragment()` gets, so a colour moved out of `light()` needs its value converted to keep its look.
- `vertex_color_is_srgb` does nothing in Compatibility. Check vertex-coloured models in the engine.
- Shadowed lights render in sRGB, so they can look brighter or darker than unshadowed ones. Adjust energy by eye.
- **Don't set Scaling 3D below 1.0 on 4.7.2.** In every browser on Windows, ANGLE upscales the depth-stencil buffer on the CPU, about 6× slower at 4K and worst in fullscreen. Fixed in 4.8 ([godot#119317](https://github.com/godotengine/godot/issues/119317), [PR #124310](https://github.com/godotengine/godot/pull/124310)).

**Particles:**

- Work: GPU particles with sphere, box and heightfield colliders, and sphere and box attractors.
- Missing: sub-emitters, `emit_particle()`, particle trails, SDF colliders and vector-field attractors. Godot skips them with a one-time editor warning ([emit_particle](https://docs.godotengine.org/en/4.7/classes/class_gpuparticles3d.html#class-gpuparticles3d-method-emit-particle), [renderer comparison](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html#feature-comparison), [GLES3 source](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/storage/particles_storage.cpp#L387)).
- Turbulence has a high GPU cost; the docs advise leaving it off for the web ([turbulence_enabled](https://docs.godotengine.org/en/4.7/classes/class_particleprocessmaterial.html#class-particleprocessmaterial-property-turbulence-enabled)).

**Shader comments are `//`.** In a `.gdshader`, `#` starts a preprocessor directive ([Shader preprocessor](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/shader_preprocessor.html)). A `#` comment line before `shader_type` makes Godot drop the `shader_type` without an error, so a particles shader loads as spatial (seen on 4.7.2). Shader samples found online often open with `#` comment lines; turn them into `//` when pasting. `check.py lint` fails on one.

## Export

- Single-threaded build (`variant/thread_support=false`), no PWA, exported as `index.html`. Leave itch's SharedArrayBuffer option off.
- Every machine needs the **4.7.2** Web export templates. Templates from another version fail.
- **The download is about 21 MB gzipped, and little of it is the project's to shrink** (2026-11-28). The engine's `index.wasm` is 10.1 MB (39.5 MB unpacked) and the pack 11.1 MB (12.8 MB). Sound is 7.2 MB of the pack, the two music tracks 4.5 MB of that, and gzip takes nothing off it; textures are 2.0 MB, scripts 1.2 MB, scenes 1.0 MB. What the pack holds and the itch.io build never loads (PhantomCamera's 2D half and its editor icons, the labs, the mixer) is about 150 KB. itch gzips the files itself. A smaller engine means an export template built without what the game leaves unused (unbuilt, so unmeasured), and a smaller pack means music at a lower quality or a track fetched after boot.
- **From the engine's start to the main menu's first frame is about 3.1 s, with nothing in it to drop** (headless Chromium on a software renderer, 4 cores, 2026-11-28; the download and the engine's own compile come before). 0.8 s is the engine before the first autoload. 0.85 s loads the autoloads' and the menu's files: Talo's scripts 0.15 s, `SceneFlow`'s with its loading card 0.13 s, the credits screen's 0.17 s, the menu's background 0.11 s. 0.7 s is the menu's `_ready`: the music's decode about 0.3 s, the campaign screen's three pictures 0.2 s. 0.4 s is the first draw, and the next frame takes 0.5 s as the menu's screens draw for the first time. The pictures and the decode are there on purpose, while the page still shows the game loading.
- The single-threaded build runs everything on the main thread: `load_threaded_request` blocks, so its progress jumps from 0 to 1. Load while the screen is black. `SceneFlow`'s loading bar moves anyway because it loads the next scene's files itself, everything a file uses before the file, and draws a frame between steps, then draws the scene's materials for the first time one a frame.
- The game pauses while its browser tab is hidden.
- **The game's icon (`application/config/icon`) is decoded at boot and encoded again as a PNG for the page's icon**, on the one thread, before the first frame ([`main.cpp#L4791`](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4791), [`display_server_web.cpp#L1069`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L1069)). At 1024 pixels that step took about 0.4 s of a 3.6 s boot (headless Chromium, 2026-11-27), so `icon.png` is 256 pixels, where it takes under 0.2 s. The export also writes it out as the page's `index.icon.png`, which every visitor downloads.
- In 4.7.2 the export's text-to-binary resource conversion drops the values of script-exported `PackedStringArray` properties saved in a `.tres`, so exported builds get the script's default. Export string lists as `Array[String]`.

## Audio

- Browsers start audio only after a click or key press. On itch, Chrome counts the Run game click, but Safari waits for a click inside the game. Start music in response to the player's first click (the web title card); never at boot.
- Web audio uses **Sample** playback. Bus effects (reverb, filters), procedural audio and reliable positional audio are unavailable. Bus volume and mute work.
- **A looping clip loops back to where `play()` started it, not to its top or its `loop_offset`.** The web doesn't loop a sample itself: when it ends, the engine starts it again at the first start's offset, and never reads the loop point ([`library_godot_audio.js#L770`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_audio.js#L770), [`#L719`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_audio.js#L719)). A 2.73 s clip played from 2.63 s repeated its last 0.1 s about nine times a second (headless Chrome, 2026-11-29), and desktop doesn't show it. So start a looping clip from 0, and don't `seek()` one. A track with an intro is a `SplitTrack`: the intro as one clip, and the rest as another that loops from its own top, started with the intro and silent until it takes over (`docs/audio.md`, Music). Every music track with an intro is cut this way.
- **Clips started together stay together** only if all are decoded first (`Audio.warm_up()`): a first play that decodes would start each one late. Each loop then restarts on its own as it ends, so two looping clips can drift apart by however far apart those restarts run (unmeasured).
- **A looping clip falls behind**, since each time round waits for the one thread: about 3 ms a loop on an idle page, 5 ms with 14 ms of work a frame and 18.5 ms with 30 ms (headless Chrome, 2026-11-29). A loop that has to stay with the music is started again now and then, as `FlightSound` does while it is silent.
- **A clip's playback position reads 1 s behind what is heard**: the engine's position counter is held at zero for a clip's first second ([`library_godot_audio.js#L657`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_audio.js#L657)). It read 0.995 s behind on an idle page and up to 1.03 s with busy frames, for as long as the music played (headless Chrome, 2026-11-29). `Audio.seconds_to_beat()` adds the second back, so time anything on the beat through it.
- **A clip's first play decodes all of it in one step, on the one thread** ([`audio_driver_web.cpp#L215`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/audio_driver_web.cpp#L215)): 0.35 s for the 65 s menu track (headless Chromium, 2026-11-26), which froze the menu's pan as the first click started the music. Decode a long clip where a stall doesn't show with `Audio.warm_up(stream)`, as the main menu does while the page still shows the game loading. A decoded clip is kept as two channels of 32-bit samples for as long as the page lives, about 23 MB a minute, and every play copies it ([`library_godot_audio.js#L152`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_audio.js#L152)), so keep clips short and don't restart a long one.
- **Sound is most of the pack.** Encode Ogg Vorbis at quality 6 (about 190 kbit/s in stereo), and a clip with the same sound in both channels as mono: the web plays mono through both anyway. A re-encode must keep the clip's length to the sample, since loops and the beat's grid count on it; libsndfile does, ffmpeg's Ogg writer doesn't for a clip under a second or so.

## Saving

- `user://` is stored in the browser's IndexedDB, written in the frame after a file is **closed**. Closing the tab triggers no save.
- Save soon after every change, never only on quit: write with `ConfigFile.save()` or a `FileAccess` you close. For a burst of changes, like a slider drag, save once the burst stops, as `Settings` does.
- Saves are best effort. Incognito mode, blocked third-party storage (itch runs the game in an iframe) or a change of hosting domain loses them. When `OS.is_userfs_persistent()` is false, keep going for the session.

## Online

- Talo's API takes requests from any origin, so the itch iframe can reach it (unverified in a browser until the access key is in). `docs/online.md` has the rest.
- A closed tab sends nothing: queued analytics go out every 15 seconds and when the window loses focus.

## Fullscreen and pointer

- itch's embed fullscreen button handles fullscreen. It fullscreens the game's iframe; the preview build's frame page has the same button.
- In browser fullscreen, Esc only leaves fullscreen. The game never receives it, so the pause menu opens whenever the game's window shrinks instead. Neither the window mode (the iframe is fullscreened from outside) nor a comparison with `screen_get_size()` (a fullscreen area can be smaller than the screen, as under a notch) tells reliably that fullscreen ended.
- Fullscreen and mouse capture work only when requested inside an input event, such as a `Button` press.
- The stretch mode is `canvas_items` with `expand` at 1152×648, so UI scales in fullscreen and mouse-motion `relative` stays in content units.

## Still unverified in a browser

Check these before relying on them: the pause on leaving fullscreen in Firefox, Safari and on itch itself (checked in Chromium only), stencil outlines on WebGL 2 (the bus's hover border relies on them: hover the bus in the preview build), the frosted UI blur in Firefox and Safari, saves inside the itch iframe in Safari (they survive a reload in Windows browsers), and whether 3D at full resolution in fullscreen is too slow on HiDPI screens: Firefox on itch drops to about 40 FPS in fullscreen on a 144 Hz screen that holds 144 everywhere else. The debug panel's Rendering switches and the settings screen's Show FPS are there to find which cost does it.

## Sources

Godot documentation is the `4.7` branch; engine source is the `4.7.2-stable` tag.

**Renderer**

- [Renderers: overall and feature comparison](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html#overall-comparison) — what Compatibility has and lacks, and its low base cost with high scaling cost.
- [Web export: WebGL version](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#webgl-version) — WebGL 2 only, no WebGPU, and Safari's WebGL 2 problems.
- [Environment and post-processing](https://docs.godotengine.org/en/4.7/tutorials/3d/environment_and_post_processing.html#glow) — glow, SSAO (Radius and Intensity only) and adjustments.
- [Lights and shadows](https://docs.godotengine.org/en/4.7/tutorials/3d/lights_and_shadows.html) — shadowed lights render in sRGB; [`max_lights_per_object`](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html#class-projectsettings-property-rendering-limits-opengl-max-lights-per-object) sets the 8-omni, 8-spot per-mesh limit.
- [StandardMaterial3D: diffuse mode](https://docs.godotengine.org/en/4.7/tutorials/3d/standard_material_3d.html#diffuse-mode) and [stencil](https://docs.godotengine.org/en/4.7/tutorials/3d/standard_material_3d.html#stencil) — Toon shading, Grow outlines and the Outline stencil mode.
- [Volumetric fog](https://docs.godotengine.org/en/4.7/tutorials/3d/volumetric_fog.html#faking-volumetric-fog-using-quads) — faking local mist with quads.
- [3D rendering limitations: color banding](https://docs.godotengine.org/en/4.7/tutorials/3d/3d_rendering_limitations.html#color-banding) — no debanding, so add dither or noise.
- [3D antialiasing](https://docs.godotengine.org/en/4.7/tutorials/3d/3d_antialiasing.html) — MSAA is the only edge antialiasing.
- [Renderers: global illumination](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html#global-illumination) — LightmapGI renders in Compatibility, but baking needs a RenderingDevice GPU.
- [`BaseMaterial3D.vertex_color_is_srgb`](https://docs.godotengine.org/en/4.7/classes/class_basematerial3d.html#class-basematerial3d-property-vertex-color-is-srgb) — no effect in Compatibility.
- [Pipeline compilations](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html) — no ubershaders, so show materials for a frame while loading.
- [`rasterizer_scene_gles3.cpp#L2420`](https://github.com/godotengine/godot/blob/4.7.2-stable/drivers/gles3/rasterizer_scene_gles3.cpp#L2420) — glow, SSAO or adjustments switch Compatibility to an extra buffer plus a post pass.

**Export**

- [Web export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html) — single-threaded is the default and suits itch.io; threaded builds need COOP/COEP headers; export as `index.html`.
- [`export_plugin.cpp#L375`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/export/export_plugin.cpp#L375) — `variant/thread_support` defaults to `false` and selects the `nothreads` templates.
- [Godot 4.7 release notes](https://godotengine.org/releases/4.7/) — per-platform export templates, which must match the engine version exactly.
- [Serving the files](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#serving-the-files) and [itch.io HTML5 docs](https://itch.io/docs/creators/html5) — gzip (itch's CDN applies it) and itch's file-count and size limits.
- [itch.io forum: experimental SharedArrayBuffer support](https://itch.io/t/2025776/experimental-sharedarraybuffer-support) — the option sets COOP/COEP, moves games to another domain and still opens a popup in Safari.
- [Background processing](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#background-processing) — the game pauses while its tab is hidden.

**Audio**

- [Web export: audio playback](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#audio-playback) — Sample playback has no bus effects, procedural audio or reliable positional audio.
- [Web export: audio](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#audio) — browsers block autoplay, so ask for a click first. Whether itch's own Run game click counts is a browser-by-browser test, not a documented fact.

**Saving**

- [Using cookies for data persistence](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#using-cookies-for-data-persistence) — `user://` needs IndexedDB, third-party storage must be allowed in an iframe, and `OS.is_userfs_persistent()` can give false positives.
- [`os_web.cpp#L227-L243`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/os_web.cpp#L227-L243) and [`library_godot_os.js#L255-L270`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_os.js#L255-L270) — closing a written file queues a sync for the next main-loop iteration, and only an engine-initiated quit flushes, so closing the tab saves nothing.

**Fullscreen and pointer**

- [Full screen and mouse capture](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#full-screen-and-mouse-capture) — both must be requested from inside an input event.
