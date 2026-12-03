/* ============================================================
   Topographic Contour SVG Generator (3-Octave Value Noise + Marching Squares)
   Renders edge-weighted contours in muted sage (#74967F) with empty center.
   ============================================================ */

function hash2(x: number, y: number): number {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453123;
  return n - Math.floor(n);
}

function vnoise(x: number, y: number): number {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = x - ix;
  const fy = y - iy;
  const ux = fx * fx * (3 - 2 * fx);
  const uy = fy * fy * (3 - 2 * fy);
  const a = hash2(ix, iy);
  const b = hash2(ix + 1, iy);
  const c = hash2(ix, iy + 1);
  const d = hash2(ix + 1, iy + 1);
  return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
}

function field(px: number, py: number): number {
  return (
    vnoise(px / 260, py / 260) * 0.65 +
    vnoise(px / 120 + 7.4, py / 120 + 3.1) * 0.25 +
    vnoise(px / 55 + 19.2, py / 55 + 11.8) * 0.1
  );
}

function edgeWeight(px: number, py: number, W: number, H: number): number {
  const dx = Math.abs((px - W * 0.5) / (W * 0.5));
  const dy = Math.abs((py - H * 0.5) / (H * 0.5));
  const m = Math.max(dx * 1.05, dy * 0.6);
  return Math.max(0, Math.min(1, (m - 0.35) / 0.5));
}

export function buildContourDataUri(): string {
  const W = 1440;
  const H = 900;
  const step = 16;
  const cols = Math.floor(W / step) + 1;
  const rows = Math.floor(H / step) + 1;
  const grid = new Float32Array(cols * rows);

  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      grid[r * cols + c] = field(c * step, r * step);
    }
  }

  const levels: number[] = [];
  for (let iso = 0.3; iso <= 0.801; iso += 0.032) {
    levels.push(iso);
  }

  const groups: string[][] = [[], [], [], []];
  const opacities = [0.16, 0.3, 0.46, 0.62];

  const interp = (v1: number, v2: number, iso: number): number => {
    const d = v2 - v1;
    return Math.abs(d) < 1e-5 ? 0.5 : (iso - v1) / d;
  };

  for (const iso of levels) {
    for (let r = 0; r < rows - 1; r++) {
      for (let c = 0; c < cols - 1; c++) {
        const x = c * step;
        const y = r * step;
        const w = edgeWeight(x + step * 0.5, y + step * 0.5, W, H);
        if (w <= 0.05) continue;

        const v0 = grid[r * cols + c];
        const v1 = grid[r * cols + c + 1];
        const v2 = grid[(r + 1) * cols + c + 1];
        const v3 = grid[(r + 1) * cols + c];

        const idx =
          (v0 > iso ? 8 : 0) |
          (v1 > iso ? 4 : 0) |
          (v2 > iso ? 2 : 0) |
          (v3 > iso ? 1 : 0);

        if (idx === 0 || idx === 15) continue;

        const top: [number, number] = [x + interp(v0, v1, iso) * step, y];
        const right: [number, number] = [x + step, y + interp(v1, v2, iso) * step];
        const bottom: [number, number] = [x + interp(v3, v2, iso) * step, y + step];
        const left: [number, number] = [x, y + interp(v0, v3, iso) * step];

        const addSeg = (p1: [number, number], p2: [number, number]) => {
          const gIdx = Math.min(3, Math.floor(w * 4));
          groups[gIdx].push(
            `M${p1[0].toFixed(1)} ${p1[1].toFixed(1)}L${p2[0].toFixed(1)} ${p2[1].toFixed(1)}`
          );
        };

        switch (idx) {
          case 1: case 14: addSeg(left, bottom); break;
          case 2: case 13: addSeg(bottom, right); break;
          case 3: case 12: addSeg(left, right); break;
          case 4: case 11: addSeg(top, right); break;
          case 5: addSeg(top, left); addSeg(bottom, right); break;
          case 6: case 9: addSeg(top, bottom); break;
          case 7: case 8: addSeg(top, left); break;
          case 10: addSeg(top, right); addSeg(left, bottom); break;
        }
      }
    }
  }

  const paths = groups
    .map((segs, i) =>
      segs.length
        ? `<g stroke="#74967F" stroke-width="1" stroke-linecap="round" stroke-opacity="${opacities[i]}" fill="none"><path d="${segs.join('')}"/></g>`
        : ''
    )
    .join('');

  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none">${paths}</svg>`;
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
}
