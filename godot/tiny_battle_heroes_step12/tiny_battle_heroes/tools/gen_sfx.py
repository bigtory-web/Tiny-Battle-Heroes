"""효과음 만들기: 외부 파일 없이 수식으로 직접 만든 소리 (CC0으로 공개).
python3 tools/gen_sfx.py  ->  assets/sfx/*.wav  (22050Hz, 16bit, 모노)"""
import numpy as np, wave, os
SR = 22050
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=None, shape=2.0):
    x = np.ones(n); na = max(1, int(SR * a)); x[:na] = np.linspace(0, 1, na)
    tail = np.linspace(1, 0, n - na) ** shape; x[na:] = tail; return x
def sweep(f0, f1, d, kind="sq"):
    tt = t(d); f = np.geomspace(f0, f1, len(tt)); ph = 2 * np.pi * np.cumsum(f) / SR
    if kind == "sq": return np.sign(np.sin(ph)) * 0.6
    if kind == "tri": return 2 / np.pi * np.arcsin(np.sin(ph))
    return np.sin(ph)
def noise(d, lp=1.0):
    n = rng.uniform(-1, 1, int(SR * d))
    if lp < 1.0:
        y = np.zeros_like(n); a = lp
        for i in range(1, len(n)): y[i] = y[i - 1] + a * (n[i] - y[i - 1])
        n = y / (np.abs(y).max() + 1e-9)
    return n
def notes(fs, d, kind="sq", gap=0.0):
    out = []
    for f in fs:
        s = sweep(f, f, d, kind) * env(int(SR * d), 0.003, shape=1.5); out.append(s); out.append(np.zeros(int(SR * gap)))
    return np.concatenate(out)
def mix(*xs):
    n = max(len(x) for x in xs); y = np.zeros(n)
    for x in xs: y[:len(x)] += x
    return y
def save(name, x, vol=0.7):
    x = x / (np.abs(x).max() + 1e-9) * vol
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())

# 전투
save("hit", mix(noise(0.08, 0.5) * env(int(SR * .08), .001, shape=3), sweep(220, 90, .08, "sin") * env(int(SR * .08), .001)), .55)
save("slash", noise(0.12, 0.25) * env(int(SR * .12), .02, shape=2) * np.linspace(0.3, 1, int(SR * .12)) ** 0.5, .45)
save("crit", mix(noise(0.14, 0.6) * env(int(SR * .14), .001, shape=2.5), sweep(330, 70, .14, "sq") * env(int(SR * .14), .001) * .6), .75)
save("shoot", sweep(1400, 500, .09, "sq") * env(int(SR * .09), .002, shape=2), .35)
save("magic", mix(sweep(500, 1300, .18, "tri") * env(int(SR * .18), .01), sweep(750, 1950, .18, "sin") * env(int(SR * .18), .01) * .5), .45)
save("heal", notes([660, 880, 1320], .07, "sin", .01), .45)
save("shield", mix(sweep(300, 900, .2, "tri") * env(int(SR * .2), .02, shape=1.2), notes([1200], .2, "sin") * .3), .45)
save("shield_break", noise(0.22, 0.8) * env(int(SR * .22), .001, shape=3) * np.sin(2 * np.pi * 2400 * t(.22)), .4)
save("die", mix(noise(0.3, 0.12) * env(int(SR * .3), .005, shape=2), sweep(180, 50, .3, "sin") * env(int(SR * .3), .005)), .6)
save("ult", mix(sweep(200, 800, .35, "sq") * env(int(SR * .35), .02, shape=1.5) * .5, notes([523, 659, 784, 1047], .08, "tri")), .6)
save("knock", noise(0.25, 0.2) * env(int(SR * .25), .03, shape=1.5), .5)
save("boom", mix(noise(0.45, 0.08) * env(int(SR * .45), .002, shape=2.2), sweep(120, 35, .45, "sin") * env(int(SR * .45), .002)), .8)
save("ember", noise(0.3, 0.35) * env(int(SR * .3), .05, shape=1) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 18 * t(.3)))), .3)
# 화면
save("click", sweep(900, 600, .03, "sq") * env(int(SR * .03), .001), .3)
save("coin", notes([988, 1319], .07, "sq"), .35)
save("buy", notes([784, 988, 1319], .06, "sq"), .4)
save("deny", notes([220, 165], .09, "sq"), .35)
save("recruit", notes([523, 784, 1047], .08, "tri"), .5)
save("merge", notes([523, 659, 784, 1047, 1319], .06, "sq"), .45)
save("levelup", notes([392, 523, 659, 784, 1047], .07, "tri", .01), .5)
save("bell", mix(*[np.sin(2 * np.pi * f * t(.9)) * env(int(SR * .9), .002, shape=3) * a for f, a in [(660, 1), (1650, .5), (2640, .25), (990, .35)]]), .5)
save("roulette", notes([1200], .025, "sq"), .25)
save("win", notes([523, 659, 784, 1047, 784, 1047], .1, "sq", .02), .45)
save("lose", notes([392, 330, 262, 196], .16, "tri", .02), .45)
save("fight", mix(noise(.15, .3) * env(int(SR * .15), .001, shape=2), notes([392, 784], .09, "sq")), .5)
print("ok", len(os.listdir(OUT)))
