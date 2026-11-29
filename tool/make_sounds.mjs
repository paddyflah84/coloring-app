// Synthesises the celebration sounds into assets/sounds/*.wav
// Run from the project root:  node tool/make_sounds.mjs
import { writeFileSync, mkdirSync } from 'node:fs';

const RATE = 22050;

// notes: [frequency Hz, start s, length s, loudness]
function render(notes, seconds) {
  const out = new Float64Array(Math.ceil(seconds * RATE));
  for (const [freq, start, length, gain] of notes) {
    const n = Math.floor(length * RATE);
    for (let i = 0; i < n; i++) {
      const t = i / RATE;
      // Bell-like: quick attack, smooth decay, a couple of soft overtones.
      const env = Math.min(1, t / 0.008) * Math.exp(-4 * t / length) * Math.min(1, (n - i) / 200);
      const w = 2 * Math.PI * freq * t;
      const k = Math.floor(start * RATE) + i;
      if (k < out.length) out[k] += gain * env * (Math.sin(w) + 0.35 * Math.sin(2 * w) + 0.12 * Math.sin(3 * w));
    }
  }
  const peak = out.reduce((m, v) => Math.max(m, Math.abs(v)), 0);
  const buf = Buffer.alloc(44 + out.length * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + out.length * 2, 4); buf.write('WAVEfmt ', 8);
  buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20); buf.writeUInt16LE(1, 22);
  buf.writeUInt32LE(RATE, 24); buf.writeUInt32LE(RATE * 2, 28);
  buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34);
  buf.write('data', 36); buf.writeUInt32LE(out.length * 2, 40);
  out.forEach((v, i) => buf.writeInt16LE(Math.round((v / peak) * 0.8 * 32767), 44 + i * 2));
  return buf;
}

const C5 = 523.25, E5 = 659.25, G5 = 783.99, C6 = 1046.5, E6 = 1318.5, G6 = 1568;

mkdirSync('assets/sounds', { recursive: true });
writeFileSync('assets/sounds/letter.wav', render([
  [E5, 0, 0.5, 1], [G5, 0.09, 0.5, 1], [C6, 0.18, 0.7, 1],
], 0.95));
writeFileSync('assets/sounds/word.wav', render([
  [C5, 0, 0.4, 1], [E5, 0.12, 0.4, 1], [G5, 0.24, 0.4, 1], [C6, 0.36, 0.6, 1],
  [G5, 0.58, 0.35, 0.9], [C6, 0.72, 1.3, 1], [E6, 0.72, 1.3, 0.8], [G6, 0.72, 1.3, 0.6], [C5, 0.72, 1.3, 0.8],
], 2.1));
console.log('Wrote sounds');
