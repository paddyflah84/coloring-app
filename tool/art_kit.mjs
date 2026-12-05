// Shapes shared by the picture scripts.
export const n1 = (v) => Math.round(v * 10) / 10;
export const c = (x, y, r) => `<circle cx="${x}" cy="${y}" r="${r}"/>`;
export const e = (x, y, rx, ry) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}"/>`;
export const p = (d) => `<path d="${d}"/>`;
export const line = (d) => `<path d="${d}" fill="none"/>`;
export const blob = (x, y, r) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#000" stroke="none"/>`;
export const solid = (d) => `<path d="${d}" fill="#000"/>`;
export const rr = (x, y, w, h, r) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}"/>`;

// Cartoon eye: black with a white sparkle.
export const eye = (x, y, r = 28) => blob(x, y, r) +
  `<circle cx="${n1(x + r * 0.32)}" cy="${n1(y - r * 0.35)}" r="${n1(r * 0.33)}" fill="#fff" stroke="none"/>`;

// Two-cheeked muzzle, split down the middle. d is the cheek centre's offset.
export function muzzle(x, y, d, rx, ry) {
  const h = n1(ry * Math.sqrt(1 - (d / rx) ** 2));
  return p(`M${x} ${y - h} A${rx} ${ry} 0 1 0 ${x} ${y + h} A${rx} ${ry} 0 1 0 ${x} ${y - h} Z`) +
    line(`M${x} ${y - h} L${x} ${y + h}`);
}

// Closed scalloped ring (manes, bushes, clouds).
export function scallop(x, y, rx, ry, n) {
  const pt = (i) => {
    const a = (i / n) * Math.PI * 2 - Math.PI / 2;
    return [x + rx * Math.cos(a), y + ry * Math.sin(a)];
  };
  let d = '';
  for (let i = 0; i <= n; i++) {
    const [px, py] = pt(i);
    if (i === 0) { d = `M${n1(px)} ${n1(py)}`; continue; }
    const [qx, qy] = pt(i - 1);
    const r = n1(Math.hypot(px - qx, py - qy) * 0.56);
    d += ` A${r} ${r} 0 0 1 ${n1(px)} ${n1(py)}`;
  }
  return p(d + ' Z');
}

export function star(x, y, r) {
  let d = '';
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2 - Math.PI / 2;
    const q = i % 2 ? r * 0.45 : r;
    d += `${i ? 'L' : 'M'}${n1(x + q * Math.cos(a))} ${n1(y + q * Math.sin(a))} `;
  }
  return p(d + 'Z');
}

export function sun(x, y, r) {
  let s = '';
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    const at = (q) => `${n1(x + q * Math.cos(a))} ${n1(y + q * Math.sin(a))}`;
    s += line(`M${at(r + 22)} L${at(r + 50)}`);
  }
  return s + c(x, y, r);
}

export const cloud = (x, y, s = 1) => scallop(x, y, 95 * s, 45 * s, 8);
export const flower = (x, y, s = 1) =>
  line(`M${x} ${y} L${x} ${y + 115 * s}`) + scallop(x, y, 52 * s, 52 * s, 6) + c(x, y, 22 * s);
export const ground = (y) => p(`M-40 ${y} Q500 ${y - 60} 1040 ${y} L1040 1040 L-40 1040 Z`);
export const wheel = (x, y, r) => c(x, y, r) + c(x, y, r * 0.55);
/** Crescent moon, opening to the right. */
export const moon = (x, y, r) =>
  p(`M${x} ${y - r} A${r} ${r} 0 1 0 ${x} ${y + r} A${n1(r * 0.42)} ${r} 0 1 1 ${x} ${y - r} Z`);
/** Full moon with a sleepy smile. */
export const sleepyMoon = (x, y, r) => c(x, y, r) +
  line(`M${n1(x - r * 0.55)} ${n1(y - r * 0.1)} Q${n1(x - r * 0.35)} ${n1(y + r * 0.08)} ${n1(x - r * 0.15)} ${n1(y - r * 0.1)} ` +
    `M${n1(x + r * 0.15)} ${n1(y - r * 0.1)} Q${n1(x + r * 0.35)} ${n1(y + r * 0.08)} ${n1(x + r * 0.55)} ${n1(y - r * 0.1)} ` +
    `M${n1(x - r * 0.3)} ${n1(y + r * 0.35)} Q${x} ${n1(y + r * 0.6)} ${n1(x + r * 0.3)} ${n1(y + r * 0.35)}`);
/** A smooth band along a path, w wide, outlined like every other shape. */
export const tube = (d, w) =>
  `<path d="${d}" fill="none" stroke-width="${w + 14}"/><path d="${d}" fill="none" stroke="#fff" stroke-width="${w - 14}"/>`;
let clips = 0;
/** Parts trimmed to the shape d (stripes, spots), then d's outline again on top. */
export const clipTo = (d, ...parts) => {
  const id = `clip${++clips}`;
  return `<clipPath id="${id}"><path d="${d}"/></clipPath><g clip-path="url(#${id})">${parts.join('')}</g>` +
    `<path d="${d}" fill="none"/>`;
};
