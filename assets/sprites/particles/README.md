# Particle sprites

Curated from Kenney's Particle Pack (CC0, credited in `credits.txt`). The raw pack is in
`ProjectCabbage_assetSources/kenney_particle-pack`. Every sprite is white with the shape in alpha,
so the material (and the particle's colour ramp, via vertex colour) tints it. Smoke is 256 px,
the rest 128 px, all VRAM compressed with mipmaps.

## Ready materials

All but `stink_wisp.tres` are `StandardMaterial3D`: unshaded, particle billboard (keeps scale), vertex colour as albedo,
albedo white. Put one on the draw pass mesh (a `QuadMesh`) of a `GPUParticles3D` / `CPUParticles3D`
and tint it with the emitter's `color` and colour ramp, so every effect shares these few materials.
Every emitter's look must also be drawn by `worlds/components/shader_warmup.tscn` (a test checks it).

| Material | Texture | Blend | Suits |
| --- | --- | --- | --- |
| `dust_puff.tres` | smoke_04 | alpha | dust off a landing crate, a stamp hitting paper, a puff from the cabbage gun |
| `debris_fleck.tres` | dirt_01 | alpha | soil and leaf bits off a squashed or chopped cabbage |
| `ring.tres` | circle_02 | alpha | an impact or "sold" shockwave flat on the desk |
| `glint.tres` | light_01 | additive | a coin's glint, a glass or metal catching the lamp |
| `ink_splat.tres` | scorch_02 | alpha | ink splats, stamp marks, burn or soot marks |
| `radio_note.tres` | radio_notes.svg (our own, 2 frames: quaver, beamed pair) | alpha | the music notes off the playing desk radio (`entities/radio/radio.tscn`, drift: `entities/radio/radio_notes_drift.tres`) |
| `stink_wisp.tres` | none: a `ShaderMaterial` (`assets/shaders/stink_wisp.gdshader`) drawing one wavy strand | alpha | stink lines rising off a rotten cabbage (`entities/components/stink_lines.tscn`) |

## Textures

| Files | Suits |
| --- | --- |
| `smoke_01`–`smoke_10` | dust, steam, exhaust, a smoky office haze |
| `dirt_01`–`dirt_03` | soil clods, crumbs, debris |
| `circle_01`–`circle_05` | rings, ripples, soft round blobs |
| `spark_01`–`spark_07` | dull sparks from machines (tint down, never festive) |
| `scorch_01`–`scorch_03` | burns, ink and soot splats |
| `scratch_01` | a scuff or scratch mark |
| `trace_01`–`trace_07` | streaks and speed lines behind thrown things |
| `light_01`–`light_03` | soft glows and glints |
| `twirl_01`–`twirl_03` | swirling dust, a draught through the window |
| `window_01`–`window_04` | window-shaped glints on glass |
| `muzzle_01` | the cabbage gun's muzzle flash |
