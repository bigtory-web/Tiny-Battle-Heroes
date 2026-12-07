// @ts-check
// 기사(knight) 64×64 게임 스프라이트 시험: createFigure 부품 + 1 px 짙은 갈색 외곽선, 마젠타 바탕(나중에 빼냄).
// 얼굴(눈·눈썹)은 엔진에서 그리지 않고 게임의 얼굴 본(stamp_face.ps1)을 찍는다.
import { createApp, setFrame, withUrlEnv, bakeScene, Z, rampFrom, buildPalette, registerPalette, sheetEnv,
  createFigure, actorBoxes, shapeNormals, hexToLinear } from './engine/pixelcore.js';

const FRAME = { width: 128, height: 128 };                   // px:size
setFrame(FRAME.width, FRAME.height);
const W = FRAME.width, H = FRAME.height;
const KEY = /** @type {[number, number]} */ ([-0.6, -0.8]);   // 빛은 왼쪽 위
const OUT = 0x430e04;                                       // 기사의 짙은 갈색 외곽선

const GOLD = [0x6b3a0a, 0xa8640c, 0xd9971a, 0xf2c234, 0xfbe68a];
const PLATE = [0x9a8c94, 0xc4b6bc, 0xdcd0d2, 0xf0e8e6, 0xfcf8f4];
const SKIN = [0xc07850, 0xe8a27a, 0xf8c8a0, 0xfdd7b4, 0xffe8d0];
const HAIR = [0xb06a0e, 0xe0a428, 0xf4c850, 0xfbe28e, 0xfff4c0];
const CAPE = [0x1a2050, 0x2c3a8a, 0x4458b8, 0x6a80d8];
const STEEL = [0x707482, 0xa2a6b4, 0xc8ccd6, 0xe6eaf0, 0xffffff];
const GRIP = [0x4a2410, 0x7a4420, 0xa86a38];
const MAG = [0xff00ff];
const ALL = [GOLD, PLATE, SKIN, HAIR, CAPE, STEEL, GRIP, [OUT, 0x7a1e0a], [0xc000c0, 0xff00ff]];
registerPalette('knight', buildPalette({ ramps: ALL }));
const BASE = sheetEnv({ key: KEY, ambient: 0.2, intensity: 1.15, warm: 0.4 });
const ENV = withUrlEnv({ palette: 'knight', ...BASE, bloom: { threshold: 0.8, intensity: 0.6, radius: 2 } });
const NOLIGHT = new URLSearchParams(location.search).has('flat');

// 부품: 뒤 → 앞
const fig = createFigure({
  size: [72, 72], outline: OUT, light: KEY, selout: false,
  parts: {
    plume: { ramp: PLATE },
    cape: { ramp: CAPE },
    legFar: { ramp: PLATE, dim: 1, pattern: (u, v) => (v < 2.5 ? -1 : 0) },
    legNear: { ramp: PLATE, pattern: (u, v) => (v < 2.5 ? -1 : 0) },
    body: { ramp: PLATE },
    belt: { ramp: GOLD },
    tabard: { ramp: GOLD },
    gem: { ramp: CAPE, flat: true, base: 2 },
    pad: { ramp: GOLD, finish: 'metal', base: 2 },
    blade: { ramp: STEEL, finish: 'metal', base: 2 },
    guard: { ramp: GOLD },
    grip: { ramp: GRIP },
    arm: { ramp: PLATE },
    hair: { ramp: HAIR },
    face: { ramp: SKIN, flat: true, base: 3 },
    bangs: { ramp: HAIR, join: 'hair' },
    helm: { ramp: GOLD, finish: 'metal', base: 2 },
    visor: { ramp: PLATE },
    slit: { ramp: [OUT], flat: true },
    shield: { ramp: PLATE, pattern: (u, v) => (Math.hypot(u - 12, v - 12) > 6.2 ? 1 : 0) },
    rim: { ramp: GOLD, finish: 'metal', base: 2 },
    star: { ramp: GOLD, flat: true, base: 4 },
  },
});
const P = fig.part;
const STAR = new Set([0xfbe68a]);

function build() {
  fig.begin({ turn: 1 });
  // 깃털: 투구 꼭대기에서 왼쪽 위로 크게 휘어 나감
  fig.ellipse(-4, 41, 5, 4, P.plume, 0.2);
  fig.ellipse(-10, 45, 6.5, 4.5, P.plume, -0.2);
  fig.ellipse(-16, 42, 5, 4, P.plume, -0.6);
  fig.ellipse(-19, 37, 3, 3, P.plume, 0);
  // 망토 자락(왼쪽 아래)
  fig.ellipse(-10, 7, 5, 4, P.cape, -0.3);
  // 다리(발끝은 금색 대신 어두운 판)
  fig.capsule(-5, 6, -5, 1.5, 2.8, 3, P.legFar);
  fig.capsule(3, 6, 3, 1.5, 2.8, 3, P.legNear);
  // 몸통 + 금 앞판 + 파란 보석 + 어깨받이
  fig.solid(1.3); fig.ellipse(-1, 12, 8, 8, P.body); fig.solid(0);
  fig.capsule(-7.5, 6.5, 5.5, 6.5, 1.2, 1.2, P.belt);
  fig.poly([-4, 2, 1, -3], [16, 16, 4, 4], 4, P.tabard);
  fig.ellipse(-1, 10, 1, 2, P.gem);
  fig.ellipse(-8, 17, 3.5, 2.5, P.pad); fig.ellipse(6, 17, 3.5, 2.5, P.pad);
  // 검: 넓고 휜 칼날(왼쪽 위로) + 금 코등이 + 손잡이
  fig.capsule(-13, 15, -19, 19.5, 3.5, 3.5, P.blade);
  fig.capsule(-19, 19.5, -27, 22, 3.5, 1.5, P.blade);
  fig.capsule(-12, 11, -13.5, 17, 1, 1, P.guard);
  fig.capsule(-9, 12, -11.5, 14, 1.3, 1.3, P.grip);
  // 팔(검 쥔 손)
  fig.capsule(-5, 15, -9, 12, 2.6, 2.6, P.arm);
  // 머리: 머리카락 → 얼굴 → 앞머리 → 투구
  fig.solid(1); fig.ellipse(-1, 27, 11.5, 9, P.hair); fig.solid(0);
  fig.ellipse(1, 23.5, 7.5, 4.5, P.face);
  fig.poly([-7, 9, 9, 6, 4, 2, 0, -2, -4, -7], [30, 30, 26, 27, 25, 27, 25, 27, 25, 24], 10, P.bangs);
  fig.solid(1); fig.ellipse(-1, 33, 11.5, 6.5, P.helm); fig.solid(0);
  fig.capsule(-7, 30.5, 8, 30.5, 1.8, 1.8, P.visor);
  for (const u of [-4, -1, 2, 5]) fig.line(u, 31.5, u, 29.5, P.slit);
  // 방패(오른쪽 앞)
  fig.solid(0.5); fig.ellipse(12, 12, 8.5, 10, P.rim); fig.ellipse(12, 12, 6.4, 7.8, P.shield); fig.solid(0);
  const su = [12, 13.2, 18, 13.2, 12, 10.8, 6, 10.8], sv = [18.5, 13.2, 12, 10.8, 5.5, 10.8, 12, 13.2];
  fig.poly(su, sv, 8, P.star);
  fig.finish();
}

/** @param {any} app */
const scene = (app) => ({
  camera: { x: 0, y: 0 },
  enter() {
    const baked = bakeScene({ seed: 1, view: [W, H], size: [W, H], layers: [{ name: 'surface', z: Z.SURFACE, parallax: 1 }],
      stages: [{ name: 'paper', paint(ctx) {
        const L = ctx.layers.surface;
        L.brush({ z: Z.WALL, occ: 0 }); L.rect(0, 0, W, H, 0xff00ff);
        build();
        const Z0 = Z.SURFACE;
        L.brush({ z: Z0, occ: 0, emis: 0, nx: 0, ny: 0 });
        fig.draw(/** @type {any} */ ({ rect: (x, y, w, h, c) => L.rect(x, y, w, h, c) }), 32, 63);
        if (!NOLIGHT) {
          const o = { zMin: Z0 - 0.01, zMax: Z0 + 0.01, light: [-0.6, -0.8] };
          shapeNormals(L, 9, 14, 27, 17, 'sphere', o);    // 깃털
          shapeNormals(L, 20, 27, 24, 19, 'sphere', o);   // 머리
          shapeNormals(L, 19, 24, 25, 14, 'dome', o);     // 투구
          shapeNormals(L, 23, 43, 17, 17, 'cylinder', o); // 몸통
          shapeNormals(L, 35, 41, 19, 21, 'sphere', o);   // 방패
          // 방패 별만 스스로 빛남
          for (let y = 44; y < 60; y++) for (let x = 37; x < 52; x++) if (L.colorAt(x, y) === 0xfbe68a) L.setEmis(x, y, 130);
        }
      } }] });
    app.renderer.setEnvironment(ENV);
    app.renderer.preloadPalette('knight');
    app.setLayers(baked);
  },
  /** @param {any} r */
  render(r) {
    if (!NOLIGHT) r.addLight({ x: 44, y: 51, color: hexToLinear(0xffd070), intensity: 0.22, radius: 14, kind: 'point', name: 'star' });
  },
  drawUi() {},
  time() {},
  inspect: () => ({ warnings: [], views: 1, cells: 1, figure: 48, loop: 0 }),
  boxes: () => actorBoxes(),
});

const app = await createApp({ canvas: /** @type {HTMLCanvasElement} */ (document.getElementById('view')), ...FRAME, seed: 1,
  scenes: { main: scene }, initial: 'main' });
app.start();
