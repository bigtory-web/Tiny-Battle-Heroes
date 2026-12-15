# Roxy in motion

**Start with [Roxy.mp4](Roxy.mp4).** The 12-second loop opens on a breathing idle, turns through 360°, then settles back into the opening view. It contains 360 rendered frames at 1080 × 1080, 30 fps. [Preview GIF](Roxy-preview.gif) · [Opening still](Roxy.png) · [Twelve views](Review.png)

**Inspect [Roxy.html](Roxy.html)** in a WebGL browser. Drag to orbit, scroll to zoom, or use Front and Back. Spin and Idle run independently. Space pauses both. The page embeds the model and needs no server. Keep the MP4 beside it for fallback playback if WebGL is unavailable.

## What is 3D

[Roxy.glb](Roxy.glb) is a new mesh modeled in JavaScript from the artist’s Roxy portrait and turntable references. I used the front view for proportions and inferred depth, hidden surfaces and the positions of the equipment from the other views. The poses vary across those views, so this is one interpretation of the design. The curls, ears, tunic, folded cape, sword and stone shield have geometry and can be viewed from new angles.

Node.js generated the surfaces, vertex colors, normals, baked ambient shading and two glTF animation clips. **Idle** lasts four seconds and moves the torso, head, eyes, arms and cape. **Turntable** rotates the root once in eight seconds. The film uses its own eased camera orbit while playing Idle. A local software renderer projected the triangles and resolved depth at 1800 × 1800. FFmpeg downsampled and encoded the video. No Blender, downloaded models, image generation or external libraries were needed.

## What is simulated

The video, GIF and PNGs are flat renders. The preview lighting, backdrop and floor shadow are presentation effects. The eyes are curved surface details that compress for a blink. The cape swings as one piece. There is no cloth simulation, skeletal skinning or attack clip. The source artwork’s fine fur, grain and lighting are approximated. Intersections and thin edges can show in close-ups. Other GLB viewers may light the colors differently.

**Use this to judge the silhouette and motion at gameplay size.** At 212,512 triangles, this study needs simplification, a proper rig and device testing before production use.

## Files and checks

The source scripts are `model.js`, `build.js`, `scene.js`, `render.js` and `viewer.js`. The `frames/` folder contains the 360 lossless render frames (about 714 MB). The small reference and proof PNGs are working images. I checked the video decode, framing, mesh indices, normals and embedded GLB data. Browser access was blocked, so the interactive page remains untested in a browser.
