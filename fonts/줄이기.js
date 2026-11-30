// 갈무리11 줄이기: KS X 1001 한글 2,350자 + 영어·숫자·기호 + 게임 파일에 나오는 글자 → WOFF2
// 다시 만들기: 임시 폴더에 npm install --ignore-scripts subset-font@2.9.0 뒤, node fonts/줄이기.js . <그 폴더>
// 게임 글에 2,350자 밖의 새 한글이 들어가면 다시 돌려야 해요.
const fs = require('fs'), path = require('path'), assert = require('assert');
const [root, tool] = process.argv.slice(2);
const subsetFont = require(path.join(tool, 'node_modules', 'subset-font'));
const set = new Set();
const dec = new TextDecoder('euc-kr');
for (let hi = 0xB0; hi <= 0xC8; hi++) for (let lo = 0xA1; lo <= 0xFE; lo++) set.add(dec.decode(new Uint8Array([hi, lo])));
assert.strictEqual([...set].filter(c => c >= '가' && c <= '힣').length, 2350);
for (const [a, b] of [[0x20, 0x7E], [0xA0, 0x17F], [0x2000, 0x206F], [0x20A0, 0x20BF], [0x2100, 0x214F], [0x2150, 0x21FF], [0x2200, 0x22FF], [0x2300, 0x23FF], [0x2460, 0x24FF], [0x2500, 0x27BF], [0x3000, 0x303F], [0x3131, 0x318E], [0x3200, 0x33FF], [0xFF01, 0xFF5E]])
  for (let c = a; c <= b; c++) set.add(String.fromCodePoint(c));
const game = new Set();
for (const f of ['index.html', 'data.js', 'engine.js', 'fx.js']) for (const c of fs.readFileSync(path.join(root, f), 'utf8')) if (c >= ' ') { set.add(c); game.add(c); }
const text = [...set].join('');
(async () => {
  for (const n of ['Galmuri11', 'Galmuri11-Bold']) {
    const src = fs.readFileSync(path.join(root, 'fonts', n + '.ttf'));
    const out = await subsetFont(src, text, { targetFormat: 'woff2' });
    fs.writeFileSync(path.join(root, 'fonts', n + '.woff2'), out);
    console.log(n, src.length, '->', out.length);
  }
})();
