# Roxy · Grove Guardian

[Watch the main loop](Roxy_tft.mp4) · [Watch from the board](Roxy_tft-board.mp4) · [Nine views](Review.png) · [Preview GIF](Roxy_tft-preview.gif)

Both films run for 10 seconds at 1080 × 1080 and 30 fps. Roxy breathes and blinks for two seconds, raises her shield and swings for two seconds, then turns once in six seconds. The board camera looks down 45° from the sword side. The first and last poses meet at the loop boundary. The films are silent.

## Inspect the model

Open [Roxy_tft.html](Roxy_tft.html) locally in a WebGL browser. Drag to orbit, scroll or pinch to zoom, and press Space to pause. **Board 45°** sets the gameplay view. **Attack** repeats the swing so you can pause it and orbit around the pose. **Reset** returns to the opening view. The 1.87 MB page embeds the GLB and needs no server. Keep the main MP4 alongside it for the fallback when WebGL is unavailable.

[Roxy_tft.glb](Roxy_tft.glb) contains 49,450 indexed triangles across eight mesh nodes and 18 primitives. The earlier mesh had 212,512 triangles. This version uses about 77% fewer. Roxy stands on the origin with Y up and faces +Z. The file has no external dependencies.

| Clip | Duration | Motion |
| --- | ---: | --- |
| Idle | 4 s | Two breaths, head motion, blinks, arm and cape sway |
| Turntable | 8 s | One full rotation of the root |
| Attack | 2 s | Weight shift, high guard, sword cut, follow-through and recovery |

The films use the GLB’s Idle and Attack poses. The film camera makes an eased orbit during Idle for the last six seconds. The separate Turntable clip in the GLB and viewer rotates at constant speed.

## Design and construction

I used Roxy’s original portrait and eight turn views to interpret the shapes in depth. I lifted her gaze, opened up the bear ears, grouped her chestnut curls into broad swept locks, widened her boots and emphasized the gold fittings. The larger moss cushions and bevelled stone plates keep the shield legible in a small silhouette. The green cape has broad folds and a light hem. The jewel in the guard and the display platform are new design choices.

The character, face, hair, clothing, sword, shield and leaves are 3D mesh surfaces. The painted effect comes from gradients and baked ambient shading in vertex colors. No source image is projected onto the model. The films, GIF and review sheet are flat renders of that geometry. The rim light, depth outlines, platform, shadow and background are presentation effects. The WebGL viewer uses similar lighting and a simple shadow. Other GLB viewers will light the materials differently.

## Limits

- The motion uses rigid parented parts. There is no skeleton, skinning, cloth simulation or collision solver. The feet stay planted, the cape moves in one piece and the wrist can look stiff.
- The eyes are curved panels that compress for a blink. From above, the bangs and scarf hide part of the face. Thin leaf edges, gaps and intersections around the hair, hands and cape are easier to see close up. The stylized moss still looks like rounded clumps.
- The triangle target is met. Performance on a crowded game board has not been profiled.

## Rebuild and checks

Run `node make.js` from this directory with the local Node.js and FFmpeg. The contact sheet uses the installed Windows Georgia and Segoe UI fonts. The build writes its numbered renders in `tmp_frames/` and removes them after encoding and verification. All numbered movie frames were removed. The environment rejected the cleanup approval request for nine reference and inspection PNGs in `tmp_frames/` (6.52 MB total), so those files and the directory remain.

`model.js` constructs the shapes. `build.js` bakes shading and packs glTF. `scene.js` evaluates transforms for the viewer and renderer. `timeline.js`, `render.js` and `extras.js` produce the media. `viewer.js` builds the offline page.

`check.js` checks indices, normals, colors and projected bounds across both sequences. `verify.js` checks animation endpoints, compares the embedded GLB byte for byte, exercises the controls with a stub WebGL context in Node and fully decodes the media with FFmpeg. I inspected the renders and contact sheet. I did not run the HTML in a browser or test its shaders on a GPU.

