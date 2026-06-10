// Renders the Pulse app icon (1024x1024 PNG) with zero dependencies.
// The mark: FBLA-blue diamond on a deep-night gradient, crossed by a radar
// wave arc with a leading pulse dot — the same motif PulseMark.swift draws
// in-app, so the icon and in-app graphics stay visually identical.
//
// Usage: node scripts/generate_appicon.mjs
import { deflateSync } from 'node:zlib';
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const SIZE = 1024;
const __dirname = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(
  __dirname,
  '../Pulse/Assets.xcassets/AppIcon.appiconset/AppIcon1024.png'
);

// ---- palette (mirrors Pulse/Shared/DesignSystem/Tokens.swift) ----
const deepNight = [10, 14, 26];
const midnight = [17, 24, 39];
const fblaBlue = [0, 93, 170];
const fblaBlueLight = [38, 132, 210];
const gold = [255, 199, 44];
const white = [249, 250, 251];
const cyan = [34, 211, 238];

const px = new Uint8Array(SIZE * SIZE * 4);

const lerp = (a, b, t) => a + (b - a) * t;
const mix = (c1, c2, t) => [lerp(c1[0], c2[0], t), lerp(c1[1], c2[1], t), lerp(c1[2], c2[2], t)];
const clamp01 = (v) => Math.max(0, Math.min(1, v));
// soft edge: 1 inside, 0 outside, feathered over `feather` px
const edge = (d, feather = 2) => clamp01(0.5 - d / feather);

// Signed distance to a diamond (rotated square) centered at (cx,cy), "radius" r
function sdDiamond(x, y, cx, cy, r) {
  return (Math.abs(x - cx) + Math.abs(y - cy)) - r;
}

function put(x, y, rgb, alpha) {
  if (alpha <= 0) return;
  const i = (y * SIZE + x) * 4;
  const a = clamp01(alpha);
  px[i] = lerp(px[i], rgb[0], a);
  px[i + 1] = lerp(px[i + 1], rgb[1], a);
  px[i + 2] = lerp(px[i + 2], rgb[2], a);
  px[i + 3] = 255;
}

const C = SIZE / 2;
const R = SIZE * 0.30; // diamond radius
// Radar wave: an arc sweeping through the diamond, y = waveY(x)
const waveAmp = SIZE * 0.085;
const waveY = (x) => C + Math.sin(((x - C) / SIZE) * Math.PI * 2.2) * waveAmp;
const dotX = C + R * 0.92;
const dotR = SIZE * 0.030;

for (let y = 0; y < SIZE; y++) {
  for (let x = 0; x < SIZE; x++) {
    // 1. background: diagonal deep-night gradient + faint vignette
    const t = (x + y) / (2 * SIZE);
    let bg = mix(midnight, deepNight, t);
    const vign = clamp01(Math.hypot(x - C, y - C) / (SIZE * 0.72));
    bg = mix(bg, deepNight, vign * 0.6);
    put(x, y, bg, 1);

    // faint concentric radar rings behind the diamond
    const dist = Math.hypot(x - C, y - C);
    for (const rr of [0.40, 0.46]) {
      const ringD = Math.abs(dist - SIZE * rr) - SIZE * 0.0022;
      put(x, y, mix(fblaBlue, deepNight, 0.55), edge(ringD, 2.5) * 0.5);
    }

    // 2. diamond body: vertical blue gradient with a specular top-left sheen
    const dD = sdDiamond(x, y, C, C, R);
    if (dD < 3) {
      const ty = clamp01((y - (C - R)) / (2 * R));
      let body = mix(fblaBlueLight, fblaBlue, ty);
      const sheen = clamp01(1 - Math.hypot(x - (C - R * 0.45), y - (C - R * 0.45)) / (R * 1.1));
      body = mix(body, white, sheen * 0.22);
      put(x, y, body, edge(dD, 3));
      // inner facet line (smaller diamond outline) for a cut-gem read
      const dInner = Math.abs(sdDiamond(x, y, C, C, R * 0.62)) - SIZE * 0.004;
      put(x, y, mix(white, fblaBlueLight, 0.5), edge(dInner, 2.5) * 0.5);
    }
    // gold edge on the diamond
    const dEdge = Math.abs(dD) - SIZE * 0.0085;
    put(x, y, gold, edge(dEdge, 3) * 0.95);

    // 3. radar wave arc across everything (white, with cyan glow)
    const dy = y - waveY(x);
    const inBand = Math.abs(x - C) < SIZE * 0.36;
    if (inBand) {
      const fade = clamp01(1 - Math.abs(x - C) / (SIZE * 0.36)); // taper at ends
      put(x, y, cyan, edge(Math.abs(dy) - SIZE * 0.012, 8) * 0.35 * fade); // glow
      put(x, y, white, edge(Math.abs(dy) - SIZE * 0.006, 2.5) * 0.95 * fade);
    }

    // 4. leading pulse dot at the wave's right end
    const dDot = Math.hypot(x - dotX, y - waveY(dotX)) - dotR;
    put(x, y, cyan, edge(dDot - dotR * 0.9, 14) * 0.45); // halo
    put(x, y, white, edge(dDot, 2));
  }
}

// ---- minimal PNG encoder (8-bit RGBA, single IDAT) ----
function crc32(buf) {
  let c, table = [];
  for (let n = 0; n < 256; n++) {
    c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  let crc = 0xffffffff;
  for (let i = 0; i < buf.length; i++) crc = table[(crc ^ buf[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([len, body, crc]);
}
const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(SIZE, 0);
ihdr.writeUInt32BE(SIZE, 4);
ihdr[8] = 8;  // bit depth
ihdr[9] = 6;  // color type RGBA
// raw scanlines, filter byte 0 per row
const raw = Buffer.alloc(SIZE * (SIZE * 4 + 1));
for (let y = 0; y < SIZE; y++) {
  raw[y * (SIZE * 4 + 1)] = 0;
  Buffer.from(px.buffer, y * SIZE * 4, SIZE * 4).copy(raw, y * (SIZE * 4 + 1) + 1);
}
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk('IHDR', ihdr),
  chunk('IDAT', deflateSync(raw, { level: 9 })),
  chunk('IEND', Buffer.alloc(0)),
]);
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, png);
console.log(`wrote ${OUT} (${(png.length / 1024).toFixed(0)} KB)`);
