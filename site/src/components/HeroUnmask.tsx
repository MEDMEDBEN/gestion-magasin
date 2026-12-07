import React, { useEffect, useMemo, useRef, useState } from 'react';
import { HERO_MEDIA, KIT_PIECES, KitPiece } from '../data/catalog';
import { buildContourDataUri } from '../utils/contours';

interface HeroUnmaskProps {
  onExploreShop: () => void;
  onExploreConcept: () => void;
}

interface SpecCardState {
  piece: KitPiece;
  x: number;
  y: number;
}

interface TipState {
  piece: KitPiece;
  x: number;
  y: number;
}

const IMG_W = 1440;
const IMG_H = 1080;
const IMG_TOP = -62;

const VERT_SRC = `
attribute vec2 aPos;
varying vec2 vUv;
void main() {
  vUv = aPos * 0.5 + 0.5;
  vUv.y = 1.0 - vUv.y;
  gl_Position = vec4(aPos, 0.0, 1.0);
}
`;

const FRAG_SRC = `
precision mediump float;
uniform sampler2D uImg;
uniform sampler2D uImgB;
uniform sampler2D uTrail;
uniform vec2 uTexSize;
uniform float uTime;
varying vec2 vUv;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
    mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
  vec2 pa = p - a;
  vec2 ba = b - a;
  float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  return length(pa - ba * h);
}

void main() {
  vec3 colA = texture2D(uImg, vUv).rgb;

  float maxC = max(colA.r, max(colA.g, colA.b));
  float minC = min(colA.r, min(colA.g, colA.b));
  float chroma = maxC - minC;
  float lum = dot(colA, vec3(0.299, 0.587, 0.114));

  vec2 px = 1.6 / uTexSize;
  float gx = dot(texture2D(uImg, vUv + vec2(px.x, 0.0)).rgb - texture2D(uImg, vUv - vec2(px.x, 0.0)).rgb, vec3(0.333));
  float gy = dot(texture2D(uImg, vUv + vec2(0.0, px.y)).rgb - texture2D(uImg, vUv - vec2(0.0, px.y)).rgb, vec3(0.333));
  float grad = length(vec2(gx, gy));

  // Protect opaque diffuser & flagship hardware cores (pendant x=0.183, column x=0.500, plate x=0.805)
  vec2 p = vec2(vUv.x * 1.3333, vUv.y);
  float dPendant = sdSegment(p, vec2(0.1833 * 1.3333, 0.0), vec2(0.1833 * 1.3333, 0.675));
  float dCol = sdSegment(p, vec2(0.500 * 1.3333, 0.105), vec2(0.500 * 1.3333, 0.895));
  float dBase = sdSegment(p, vec2(0.445 * 1.3333, 0.895), vec2(0.555 * 1.3333, 0.895));
  float dDial = length(p - vec2(0.799 * 1.3333, 0.502));

  float coreLock = max(
    max(1.0 - smoothstep(0.040, 0.068, dPendant), 1.0 - smoothstep(0.014, 0.032, dCol)),
    max(1.0 - smoothstep(0.008, 0.022, dBase), 1.0 - smoothstep(0.048, 0.072, dDial))
  );

  // Cleanly key neutral studio background mist (#EAECE9) so LOOKMAN ELEC reads crisp behind
  float mistTone = smoothstep(0.68, 0.83, lum) * (1.0 - smoothstep(0.024, 0.082, chroma)) * (1.0 - smoothstep(0.012, 0.060, grad));
  float objAlpha = clamp(max(1.0 - mistTone, coreLock), 0.0, 1.0);

  // Subtle floor shadow under black column base
  float floorShadow = (1.0 - smoothstep(0.04, 0.14, length((vUv - vec2(0.500, 0.898)) * vec2(1.0, 4.5)))) * (1.0 - smoothstep(0.66, 0.88, lum));
  objAlpha = max(objAlpha, floorShadow * 0.45);

  // Animated blobby noise trail reveal
  float nz = vnoise(vUv * vec2(14.0, 10.5) + uTime * vec2(0.32, -0.18)) * 0.55
           + vnoise(vUv * vec2(34.0, 25.5) - uTime * 0.45) * 0.45;
  float tCenter = texture2D(uTrail, vUv).r;
  float tr = tCenter + (nz - 0.5) * 0.16;

  float m = smoothstep(0.40, 0.47, tr);

  // Spatial gradient rim detector for gold + champagne boundary glow
  float tX1 = texture2D(uTrail, vUv + vec2(px.x, 0.0)).r;
  float tX0 = texture2D(uTrail, vUv - vec2(px.x, 0.0)).r;
  float tY1 = texture2D(uTrail, vUv + vec2(0.0, px.y)).r;
  float tY0 = texture2D(uTrail, vUv - vec2(0.0, px.y)).r;
  float tGrad = length(vec2(tX1 - tX0, tY1 - tY0));
  float edge = smoothstep(0.010, 0.068, tGrad);

  float glow = edge * (1.0 - smoothstep(0.0, 0.22, abs(tr - 0.43)));
  float line = edge * smoothstep(0.405, 0.43, tr) * (1.0 - smoothstep(0.43, 0.455, tr));

  vec3 brassGold = vec3(0.761, 0.608, 0.322);
  vec3 champagne = vec3(1.0, 0.965, 0.875);

  // Sous la souris / le doigt : les luminaires s'effacent et laissent voir
  // la suite du nom LOOKMAN ELEC placé derrière eux (demande du 2026-12-07).
  vec3 col = colA;
  col = mix(col, brassGold, glow * 0.82);
  col = mix(col, champagne, line * 0.88);
  col += brassGold * (glow * glow) * 0.24;

  float rimAlpha = (glow * 0.56 + line * 0.72) * objAlpha;
  float outAlpha = clamp(max(objAlpha * (1.0 - m), rimAlpha), 0.0, 1.0);

  gl_FragColor = vec4(col * outAlpha, outAlpha);
}
`;

function buildLayerBCutaway(img: HTMLImageElement): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = IMG_W;
  c.height = IMG_H;
  const ctx = c.getContext('2d');
  if (!ctx) return c;

  ctx.drawImage(img, 0, 0, IMG_W, IMG_H);
  const imgData = ctx.getImageData(0, 0, IMG_W, IMG_H);
  const d = imgData.data;
  for (let i = 0; i < d.length; i += 4) {
    const r = d[i];
    const g = d[i + 1];
    const b = d[i + 2];
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    if (lum > 0.74 && Math.max(r, g, b) - Math.min(r, g, b) < 16) {
      d[i] = 224;
      d[i + 1] = 216;
      d[i + 2] = 194;
    } else {
      d[i] = Math.round(r * 0.22 + 13);
      d[i + 1] = Math.round(g * 0.26 + 19);
      d[i + 2] = Math.round(b * 0.22 + 16);
    }
  }
  ctx.putImageData(imgData, 0, 0);

  ctx.save();

  // Photometric beam cone guides under pendant
  ctx.strokeStyle = 'rgba(194, 155, 82, 0.36)';
  ctx.lineWidth = 1.2;
  ctx.setLineDash([4, 6]);
  for (const r of [95, 155]) {
    ctx.beginPath();
    ctx.arc(264, 718, r, Math.PI * 0.14, Math.PI * 0.86);
    ctx.stroke();
  }
  ctx.setLineDash([]);

  // 1. SUSPENSION NOIR & SAUGE (x=264, y=0..765)
  ctx.strokeStyle = '#DFC07C';
  ctx.lineWidth = 2.4;
  ctx.beginPath();
  ctx.moveTo(264, 0);
  ctx.lineTo(264, 282);
  ctx.stroke();

  // Cutaway DALI driver bay inside matte black upper housing
  ctx.fillStyle = '#0D110F';
  ctx.fillRect(236, 294, 56, 156);
  ctx.strokeStyle = 'rgba(223, 192, 124, 0.75)';
  ctx.lineWidth = 1.4;
  ctx.strokeRect(236, 294, 56, 156);
  for (let y = 308; y < 438; y += 12) {
    ctx.fillStyle = y % 24 === 0 ? '#C29B52' : '#74967F';
    ctx.fillRect(243, y, 42, 4);
  }

  // Dual copper/sage conductors through brass collar & sage tube
  ctx.strokeStyle = '#FFE099';
  ctx.lineWidth = 2.4;
  ctx.beginPath();
  ctx.moveTo(256, 456);
  ctx.lineTo(256, 680);
  ctx.stroke();
  ctx.strokeStyle = '#74967F';
  ctx.beginPath();
  ctx.moveTo(272, 456);
  ctx.lineTo(272, 680);
  ctx.stroke();

  // Glowing 2700K COB filament ring inside opal diffuser cup
  const cupGlow = ctx.createRadialGradient(264, 716, 4, 264, 716, 56);
  cupGlow.addColorStop(0, '#FFFDF7');
  cupGlow.addColorStop(0.32, '#FFE099');
  cupGlow.addColorStop(0.7, 'rgba(194, 155, 82, 0.78)');
  cupGlow.addColorStop(1, 'rgba(194, 155, 82, 0)');
  ctx.fillStyle = cupGlow;
  ctx.beginPath();
  ctx.arc(264, 716, 56, 0, Math.PI * 2);
  ctx.fill();

  ctx.strokeStyle = '#FFF6DF';
  ctx.lineWidth = 2.6;
  ctx.beginPath();
  ctx.arc(264, 716, 17, 0, Math.PI * 2);
  ctx.stroke();

  // 2. COLONNE LAME LED (x=720, y=112..981)
  ctx.fillStyle = '#0D110F';
  ctx.fillRect(708, 128, 24, 820);
  ctx.strokeStyle = 'rgba(223, 192, 124, 0.65)';
  ctx.lineWidth = 1.2;
  ctx.strokeRect(708, 128, 24, 820);

  const spineGlow = ctx.createLinearGradient(710, 140, 730, 140);
  spineGlow.addColorStop(0, 'rgba(194, 155, 82, 0.3)');
  spineGlow.addColorStop(0.5, '#FFFDF5');
  spineGlow.addColorStop(1, 'rgba(194, 155, 82, 0.3)');
  ctx.fillStyle = spineGlow;
  ctx.fillRect(714, 142, 12, 725);

  for (let y = 164; y < 860; y += 22) {
    ctx.fillStyle = '#DFC07C';
    ctx.fillRect(709, y, 22, 3);
  }

  ctx.strokeStyle = '#DFC07C';
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.ellipse(720, 965, 76, 12, 0, 0, Math.PI * 2);
  ctx.stroke();

  // 3. PLATINE NOIRE & VARIATEUR OR (cx=1150, cy=542)
  const dx = 1150;
  const dy = 542;

  // Exposed copper bus tracks across the 86x86 matte black plate
  ctx.strokeStyle = 'rgba(116, 150, 127, 0.72)';
  ctx.lineWidth = 1.5;
  ctx.strokeRect(1066, 404, 198, 266);
  ctx.strokeStyle = 'rgba(223, 192, 124, 0.7)';
  ctx.beginPath();
  ctx.moveTo(1066, 542);
  ctx.lineTo(dx - 54, 542);
  ctx.moveTo(dx + 54, 542);
  ctx.lineTo(1264, 542);
  ctx.moveTo(dx, 404);
  ctx.lineTo(dx, dy - 54);
  ctx.stroke();

  ctx.fillStyle = '#0D110F';
  ctx.beginPath();
  ctx.arc(dx, dy, 54, 0, Math.PI * 2);
  ctx.fill();

  for (let i = 0; i < 24; i++) {
    const a = (i / 24) * Math.PI * 2;
    const r1 = i % 3 === 0 ? 39 : 44;
    const r2 = 50;
    ctx.strokeStyle = i % 3 === 0 ? '#FFF6DF' : '#C29B52';
    ctx.lineWidth = i % 3 === 0 ? 2 : 1.1;
    ctx.beginPath();
    ctx.moveTo(dx + Math.cos(a) * r1, dy + Math.sin(a) * r1);
    ctx.lineTo(dx + Math.cos(a) * r2, dy + Math.sin(a) * r2);
    ctx.stroke();
  }

  ctx.strokeStyle = '#FFE39C';
  ctx.lineWidth = 3.2;
  ctx.beginPath();
  ctx.arc(dx, dy, 28, -Math.PI * 0.75, Math.PI * 0.55);
  ctx.stroke();

  const axleGlow = ctx.createRadialGradient(dx, dy, 2, dx, dy, 18);
  axleGlow.addColorStop(0, '#FFFFFF');
  axleGlow.addColorStop(0.5, '#DFC07C');
  axleGlow.addColorStop(1, 'rgba(194, 155, 82, 0)');
  ctx.fillStyle = axleGlow;
  ctx.beginPath();
  ctx.arc(dx, dy, 18, 0, Math.PI * 2);
  ctx.fill();

  ctx.restore();
  return c;
}

function hitTestPiece(fx: number, fy: number): KitPiece | null {
  for (const piece of KIT_PIECES) {
    const a = piece.area;
    if (a.type === 'rect') {
      if (fx >= a.x1 && fx <= a.x2 && fy >= a.y1 && fy <= a.y2) return piece;
    } else if (a.type === 'ellipse') {
      const dx = (fx - a.cx) / a.rx;
      const dy = (fy - a.cy) / a.ry;
      if (dx * dx + dy * dy <= 1) return piece;
    }
  }
  return null;
}

const SLICE_CLIPS = [
  'inset(0% 0 84% 0)',
  'inset(15% 0 68% 0)',
  'inset(31% 0 51% 0)',
  'inset(48% 0 34% 0)',
  'inset(65% 0 17% 0)',
  'inset(82% 0 0% 0)',
];

export const HeroUnmask: React.FC<HeroUnmaskProps> = ({
  onExploreShop,
  onExploreConcept,
}) => {
  const stageRef = useRef<HTMLDivElement>(null);
  const frameRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);

  const contourRef = useRef<HTMLDivElement>(null);
  const chevLRef = useRef<SVGSVGElement>(null);
  const chevTRRef = useRef<SVGSVGElement>(null);
  const wmRef = useRef<HTMLDivElement>(null);
  const g1Ref = useRef<HTMLDivElement>(null);
  const g2Ref = useRef<HTMLDivElement>(null);
  const decoRef = useRef<SVGSVGElement>(null);
  const tagsRef = useRef<HTMLDivElement>(null);
  const cardRef = useRef<HTMLDivElement>(null);
  const hintRef = useRef<HTMLDivElement>(null);

  const [glReady, setGlReady] = useState(false);
  const [introDone, setIntroDone] = useState(false);
  const [sliceDone, setSliceDone] = useState(false);
  const [loaderGone, setLoaderGone] = useState(false);
  const [tip, setTip] = useState<TipState | null>(null);
  const [spec, setSpec] = useState<SpecCardState | null>(null);
  const [scaleMetrics, setScaleMetrics] = useState({
    s: 1,
    fx: 0,
    fy: 0,
    k: 1,
    compactTags: false,
    isMobile: false,
  });
  const scaleMetricsRef = useRef(scaleMetrics);
  const lastMobWidthRef = useRef<number | null>(null);

  const contourUrl = useMemo(() => buildContourDataUri(), []);
  const reducedMotion = useMemo(
    () =>
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches,
    []
  );

  useEffect(() => {
    if (reducedMotion) {
      setIntroDone(true);
      setSliceDone(true);
      setLoaderGone(true);
      return;
    }
    const t1 = window.setTimeout(() => setIntroDone(true), 40);
    const t2 = window.setTimeout(() => setSliceDone(true), 320);
    const t3 = window.setTimeout(() => setLoaderGone(true), 400);
    const failsafe = window.setTimeout(() => {
      setIntroDone(true);
      setSliceDone(true);
      setLoaderGone(true);
    }, 1500);
    return () => {
      window.clearTimeout(t1);
      window.clearTimeout(t2);
      window.clearTimeout(t3);
      window.clearTimeout(failsafe);
    };
  }, [reducedMotion]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setSpec(null);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  useEffect(() => {
    const computeLayout = () => {
      const vw = document.documentElement.clientWidth || window.innerWidth;
      const vh = window.innerHeight;
      const isMobile = vw < 768;

      if (
        isMobile &&
        lastMobWidthRef.current !== null &&
        Math.abs(vw - lastMobWidthRef.current) < 2
      ) {
        return;
      }
      lastMobWidthRef.current = isMobile ? vw : null;

      const ar = vw / Math.max(1, vh);
      let s = 1;
      let fx = 0;
      let fy = 0;
      let k = 1;
      const portrait = ar < 1.05 || isMobile;
      const shortLandscape = !portrait && vh < 560;

      if (!portrait && !shortLandscape) {
        s = Math.max(vw / 1440, vh / 900);
        fx = (vw - 1440 * s) * 0.5;
        fy = ar > 1.65 ? (vh - 900 * s) * 0.25 : vh - 900 * s;
        k = Math.min(vw / 1440, vh / 900);
      } else if (shortLandscape) {
        s = vh / 900;
        fx = 0.62 * vw - 720 * s;
        fy = 0;
        k = Math.max(0.72, s);
      } else {
        const cardH = (cardRef.current?.offsetHeight || 190) + 18;
        const topSafe = 68;
        const availH = Math.max(200, vh - cardH - topSafe);
        s = Math.min((vw - 24) / 1140, availH / 845);
        fx = vw * 0.5 - 736 * s;
        fy = topSafe + availH - 915 * s;
        k = Math.min(1, vw / 860);
      }

      const compactTags = isMobile || (shortLandscape && vw < 700);
      const next = { s, fx, fy, k, compactTags, isMobile };
      scaleMetricsRef.current = next;
      setScaleMetrics(next);
    };

    computeLayout();
    window.addEventListener('resize', computeLayout);
    window.addEventListener('orientationchange', computeLayout);
    return () => {
      window.removeEventListener('resize', computeLayout);
      window.removeEventListener('orientationchange', computeLayout);
    };
  }, []);

  useEffect(() => {
    const stage = stageRef.current;
    const canvas = canvasRef.current;
    if (!stage || !canvas || reducedMotion) return;

    const trailCanvas = document.createElement('canvas');
    trailCanvas.width = 360;
    trailCanvas.height = 270;
    const tCtx = trailCanvas.getContext('2d');

    const gl = canvas.getContext('webgl', {
      alpha: true,
      antialias: false,
      premultipliedAlpha: true,
    });

    let prog: WebGLProgram | null = null;
    let trailTex: WebGLTexture | null = null;
    let uTimeLoc: WebGLUniformLocation | null = null;
    let disposed = false;

    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.src = HERO_MEDIA.portrait;

    const setupWebGL = (layerBCanvas: HTMLCanvasElement) => {
      if (!gl || disposed) return;
      const compile = (type: number, src: string) => {
        const sh = gl.createShader(type);
        if (!sh) return null;
        gl.shaderSource(sh, src);
        gl.compileShader(sh);
        return sh;
      };
      const vs = compile(gl.VERTEX_SHADER, VERT_SRC);
      const fs = compile(gl.FRAGMENT_SHADER, FRAG_SRC);
      if (!vs || !fs) return;
      prog = gl.createProgram();
      if (!prog) return;
      gl.attachShader(prog, vs);
      gl.attachShader(prog, fs);
      gl.linkProgram(prog);
      gl.useProgram(prog);

      const buf = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      gl.bufferData(
        gl.ARRAY_BUFFER,
        new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]),
        gl.STATIC_DRAW
      );
      const aPos = gl.getAttribLocation(prog, 'aPos');
      gl.enableVertexAttribArray(aPos);
      gl.vertexAttribPointer(aPos, 2, gl.FLOAT, false, 0, 0);

      const makeTex = (unit: number) => {
        const tex = gl.createTexture();
        gl.activeTexture(gl.TEXTURE0 + unit);
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        return tex;
      };

      makeTex(0);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
      gl.uniform1i(gl.getUniformLocation(prog, 'uImg'), 0);

      makeTex(2);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, layerBCanvas);
      gl.uniform1i(gl.getUniformLocation(prog, 'uImgB'), 2);

      trailTex = makeTex(1);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, trailCanvas);
      gl.uniform1i(gl.getUniformLocation(prog, 'uTrail'), 1);

      uTimeLoc = gl.getUniformLocation(prog, 'uTime');
      const uTexSizeLoc = gl.getUniformLocation(prog, 'uTexSize');
      gl.uniform2f(uTexSizeLoc, IMG_W, IMG_H);

      const dpr = Math.min(1.5, window.devicePixelRatio || 1);
      const rect = canvas.getBoundingClientRect();
      canvas.width = Math.min(1600, Math.max(720, Math.round((rect.width || IMG_W) * dpr)));
      canvas.height = Math.round(canvas.width * (IMG_H / IMG_W));
      gl.viewport(0, 0, canvas.width, canvas.height);

      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      setGlReady(true);
    };

    let imgInitialized = false;
    const handleImgReady = () => {
      if (imgInitialized || disposed) return;
      imgInitialized = true;
      if (tCtx) {
        tCtx.fillStyle = '#000';
        tCtx.fillRect(0, 0, trailCanvas.width, trailCanvas.height);
      }
      const layerBCanvas = buildLayerBCutaway(img);
      setupWebGL(layerBCanvas);
      startLoop();
    };

    img.onload = handleImgReady;
    if (img.complete && img.naturalWidth > 0) {
      handleImgReady();
    }

    let energy = 0;
    let lastPt: { x: number; y: number } | null = null;
    let targetPx = 0;
    let targetPy = 0;
    let curPx = 0;
    let curPy = 0;
    let rafId = 0;
    let lastTs = performance.now();

    const stampBlob = (x: number, y: number, r: number) => {
      if (!tCtx) return;
      const g = tCtx.createRadialGradient(x, y, 0, x, y, r);
      g.addColorStop(0, 'rgba(255,255,255,0.94)');
      g.addColorStop(0.58, 'rgba(255,255,255,0.56)');
      g.addColorStop(1, 'rgba(255,255,255,0)');
      tCtx.globalCompositeOperation = 'lighter';
      tCtx.fillStyle = g;
      tCtx.beginPath();
      tCtx.arc(x, y, r, 0, Math.PI * 2);
      tCtx.fill();
    };

    const applyParallax = (cx: number, cy: number) => {
      const kScale = scaleMetricsRef.current.k;
      const shift = (el: Element | null, d: number, mult = 1) => {
        if (!el) return;
        const tx = (-cx * d * mult).toFixed(2);
        const ty = (-cy * d * 0.7 * mult).toFixed(2);
        (el as HTMLElement).style.translate = `${tx}px ${ty}px`;
      };
      shift(chevLRef.current, 24);
      shift(chevTRRef.current, 24);
      shift(tagsRef.current, 20);
      shift(decoRef.current, 18);
      shift(wmRef.current, 14);
      shift(g1Ref.current, 9);
      shift(g2Ref.current, 9);
      shift(contourRef.current, 8, kScale);
      shift(cardRef.current, 7, kScale);
      shift(hintRef.current, 7, kScale);
    };

    const tick = (now: number) => {
      if (disposed) return;
      const dt = Math.min(64, now - lastTs);
      lastTs = now;

      const pLerp = 1 - Math.exp(-dt / 220);
      curPx += (targetPx - curPx) * pLerp;
      curPy += (targetPy - curPy) * pLerp;
      applyParallax(curPx, curPy);

      if (tCtx && energy > 0.004) {
        tCtx.globalCompositeOperation = 'source-over';
        const fade = 1 - Math.pow(0.05, dt / 850);
        tCtx.fillStyle = `rgba(0,0,0,${fade.toFixed(4)})`;
        tCtx.fillRect(0, 0, trailCanvas.width, trailCanvas.height);
        energy *= Math.pow(0.05, dt / 900);
        if (energy <= 0.004) {
          tCtx.fillStyle = '#000';
          tCtx.fillRect(0, 0, trailCanvas.width, trailCanvas.height);
        }
      }

      if (gl && prog && trailTex) {
        gl.useProgram(prog);
        gl.clearColor(0, 0, 0, 0);
        gl.clear(gl.COLOR_BUFFER_BIT);
        gl.activeTexture(gl.TEXTURE1);
        gl.bindTexture(gl.TEXTURE_2D, trailTex);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, trailCanvas);
        if (uTimeLoc) gl.uniform1f(uTimeLoc, now * 0.001);
        gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      }

      const movingParallax =
        Math.abs(targetPx - curPx) > 0.0015 || Math.abs(targetPy - curPy) > 0.0015;
      if (energy > 0.004 || movingParallax) {
        rafId = requestAnimationFrame(tick);
      } else {
        rafId = 0;
      }
    };

    const startLoop = () => {
      if (!rafId) {
        lastTs = performance.now();
        rafId = requestAnimationFrame(tick);
      }
    };

    const stampFromClient = (clientX: number, clientY: number, radius = 26) => {
      const cRect = canvas.getBoundingClientRect();
      if (cRect.width <= 0 || cRect.height <= 0) return;
      const tx = ((clientX - cRect.left) / cRect.width) * trailCanvas.width;
      const ty = ((clientY - cRect.top) / cRect.height) * trailCanvas.height;
      if (lastPt) {
        const dx = tx - lastPt.x;
        const dy = ty - lastPt.y;
        const dist = Math.hypot(dx, dy);
        if (dist > 70) {
          stampBlob(tx, ty, radius);
        } else {
          const r = radius + 10 * Math.min(1, dist / 18);
          const step = Math.max(2, r * 0.25);
          const count = Math.max(1, Math.ceil(dist / step));
          for (let i = 1; i <= count; i++) {
            const p = i / count;
            stampBlob(lastPt.x + dx * p, lastPt.y + dy * p, r);
          }
        }
      } else {
        stampBlob(tx, ty, radius + 4);
      }
      lastPt = { x: tx, y: ty };
      energy = 1;
      startLoop();
    };

    const handleMove = (e: PointerEvent) => {
      if (e.pointerType !== 'mouse') return;
      const rect = stage.getBoundingClientRect();
      const nx = ((e.clientX - rect.left) / rect.width) * 2 - 1;
      const ny = ((e.clientY - rect.top) / rect.height) * 2 - 1;
      targetPx = Math.max(-1, Math.min(1, nx));
      targetPy = Math.max(-1, Math.min(1, ny));

      const cRect = canvas.getBoundingClientRect();
      const fx = cRect.width > 0 ? ((e.clientX - cRect.left) / cRect.width) * IMG_W : 0;
      const fy = cRect.height > 0 ? ((e.clientY - cRect.top) / cRect.height) * IMG_H + IMG_TOP : 0;

      const hit = hitTestPiece(fx, fy);
      if (hit) {
        stage.style.cursor = 'pointer';
        setTip({ piece: hit, x: e.clientX, y: e.clientY });
      } else {
        stage.style.cursor = scaleMetricsRef.current.isMobile ? 'default' : 'crosshair';
        setTip(null);
      }

      stampFromClient(e.clientX, e.clientY, 24);
    };

    const handleTouchStart = (e: TouchEvent) => {
      if (e.touches.length !== 1) return;
      lastPt = null;
      const t = e.touches[0];
      stampFromClient(t.clientX, t.clientY, 34);
    };

    const handleTouchMove = (e: TouchEvent) => {
      if (e.touches.length !== 1) return;
      const t = e.touches[0];
      stampFromClient(t.clientX, t.clientY, 30);
    };

    const handleLeave = () => {
      lastPt = null;
      targetPx = 0;
      targetPy = 0;
      setTip(null);
      startLoop();
    };

    stage.addEventListener('pointermove', handleMove);
    stage.addEventListener('pointerleave', handleLeave);
    stage.addEventListener('touchstart', handleTouchStart, { passive: true });
    stage.addEventListener('touchmove', handleTouchMove, { passive: true });
    stage.addEventListener('touchend', handleLeave, { passive: true });
    stage.addEventListener('touchcancel', handleLeave, { passive: true });

    return () => {
      disposed = true;
      if (rafId) cancelAnimationFrame(rafId);
      stage.removeEventListener('pointermove', handleMove);
      stage.removeEventListener('pointerleave', handleLeave);
      stage.removeEventListener('touchstart', handleTouchStart);
      stage.removeEventListener('touchmove', handleTouchMove);
      stage.removeEventListener('touchend', handleLeave);
      stage.removeEventListener('touchcancel', handleLeave);
    };
  }, [reducedMotion]);

  const handleStageClick = (e: React.MouseEvent<HTMLDivElement>) => {
    const target = e.target as HTMLElement;
    if (target.closest('button') || target.closest('a') || target.closest('[data-spec-card]')) {
      return;
    }
    const cRect = canvasRef.current?.getBoundingClientRect();
    if (!cRect || cRect.width <= 0 || cRect.height <= 0) return;
    const fx = ((e.clientX - cRect.left) / cRect.width) * IMG_W;
    const fy = ((e.clientY - cRect.top) / cRect.height) * IMG_H + IMG_TOP;
    const hit = hitTestPiece(fx, fy);
    if (hit) {
      setSpec({ piece: hit, x: e.clientX, y: e.clientY });
    } else {
      setSpec(null);
    }
  };

  const openPieceFromTag = (piece: KitPiece, e: React.MouseEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    const r = e.currentTarget.getBoundingClientRect();
    setSpec({ piece, x: r.right + 12, y: r.top + r.height * 0.5 });
  };

  const specStyle = useMemo(() => {
    if (!spec || typeof window === 'undefined') return undefined;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    if (vw < 768) {
      return {
        left: '14px',
        right: '14px',
        bottom: 'calc(14px + env(safe-area-inset-bottom))',
        width: 'auto',
      } as React.CSSProperties;
    }
    const left = Math.min(vw - 296, Math.max(16, spec.x + 20));
    const top = Math.min(vh - 240, Math.max(76, spec.y - 95));
    return { left: `${left}px`, top: `${top}px` } as React.CSSProperties;
  }, [spec]);

  const tipStyle = useMemo(() => {
    if (!tip || typeof window === 'undefined') return undefined;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const flipX = tip.x > vw - 220;
    const flipY = tip.y > vh - 100;
    return {
      left: `${flipX ? tip.x - 190 : tip.x + 18}px`,
      top: `${flipY ? tip.y - 64 : tip.y + 16}px`,
    } as React.CSSProperties;
  }, [tip]);

  const { k } = scaleMetrics;

  return (
    <section
      ref={stageRef}
      onClick={handleStageClick}
      aria-label="Présentation interactive LOOKMAN ELEC luminaires et appareillage"
      className="hero-stage flex flex-col justify-end md:block"
    >
      {/* Opening 10-Strip Slice-Wipe Loader */}
      {!loaderGone && (
        <div
          aria-hidden="true"
          className="fixed inset-0 z-50 pointer-events-none flex flex-col"
        >
          {Array.from({ length: 10 }).map((_, idx) => (
            <div
              key={idx}
              style={{
                animationDelay: introDone ? `${(idx % 4) * 38}ms` : '0ms',
              }}
              className={`flex-1 bg-[#0D110F] ${
                introDone ? (idx % 2 === 0 ? 'anim-strip-l' : 'anim-strip-r') : ''
              }`}
            />
          ))}
          {!introDone && (
            <div className="absolute inset-0 flex flex-col items-center justify-center gap-3 anim-flicker px-4 text-center">
              <div className="relative">
                <span
                  className="font-display font-extrabold text-[clamp(30px,7vw,68px)] tracking-[0.06em] text-[#C29B52] absolute inset-0 translate-x-[4px] opacity-40 whitespace-nowrap"
                  aria-hidden="true"
                >
                  LOOKMAN ELEC
                </span>
                <span className="font-display font-extrabold text-[clamp(30px,7vw,68px)] tracking-[0.06em] text-[#EEF1ED] relative whitespace-nowrap">
                  LOOKMAN ELEC
                </span>
              </div>
              <span className="mono-soft text-[11px] tracking-[0.22em] text-[#74967F]">
                SYSTEME LUMIERE · ORAN
              </span>
            </div>
          )}
          <div
            className="absolute bottom-0 left-0 right-0 h-[3px] bg-gradient-to-r from-[#74967F] via-[#C29B52] to-[#DFC07C] origin-left transition-transform duration-300"
            style={{ transform: introDone ? 'scaleX(1)' : 'scaleX(0.75)' }}
          />
        </div>
      )}

      {/* Contour Topographic Layer */}
      <div
        ref={contourRef}
        className="hero-contour"
        style={{
          backgroundImage: `url("${contourUrl}")`,
          backgroundSize: '100% 100%',
        }}
        aria-hidden="true"
      />

      {/* Mobile Responsive Background Wordmark & Chevrons */}
      <div className="md:hidden absolute inset-0 pointer-events-none z-[2] overflow-hidden" aria-hidden="true">
        <svg viewBox="0 0 400 700" preserveAspectRatio="none" className="absolute inset-0 w-full h-full">
          <polygon points="220,-40 278,-40 420,92 362,92" fill="#0D110F" fillOpacity="0.88" />
          <line x1="220" y1="-40" x2="362" y2="92" stroke="#C29B52" strokeWidth="1.5" />
          <polygon points="-10,360 36,360 88,415 88,425 -10,510 -10,468 48,418" fill="#74967F" fillOpacity="0.85" />
          <polyline points="36,360 88,415 88,425" fill="none" stroke="#C29B52" strokeWidth="1.5" />
        </svg>

        <div className="hero-wordmark-mobile">
          <span className="wm-mob-primary">LOOKMAN</span>
          <span className="wm-mob-secondary">ELEC</span>
          <div className="mt-2 h-[22px] px-3 rounded-full border border-[#1B231E]/12 bg-[#F7F8F6]/70 backdrop-blur-md flex items-center justify-center gap-2">
            <span className="w-1.5 h-1.5 rounded-full bg-[#4E6C58]" />
            <span className="mono-soft text-[10px] text-[#536058]">
              ÉCLAIRAGE &amp; 48 V
            </span>
          </div>
        </div>
      </div>

      {/* Scaled 1440x900 Design Frame */}
      <div
        ref={frameRef}
        className="hero-frame z-[5]"
        style={{
          transform: `translate(${scaleMetrics.fx}px, ${scaleMetrics.fy}px) scale(${scaleMetrics.s})`,
        }}
      >
        {/* Chevrons Noir, Sauge & Or Desktop */}
        <svg
          ref={chevTRRef}
          viewBox="0 0 1440 900"
          className={`hidden md:block absolute inset-0 w-[1440px] h-[900px] overflow-visible pointer-events-none ${
            introDone ? 'anim-chev-r' : 'opacity-0'
          }`}
          aria-hidden="true"
        >
          <polygon
            points="580,-360 738,-360 1510,208 1352,208"
            fill="#0D110F"
            fillOpacity="0.92"
          />
          <line
            x1="580"
            y1="-360"
            x2="1352"
            y2="208"
            stroke="#C29B52"
            strokeWidth="2.2"
          />
        </svg>

        <svg
          ref={chevLRef}
          viewBox="0 0 1440 900"
          className={`hidden md:block absolute inset-0 w-[1440px] h-[900px] overflow-visible pointer-events-none ${
            introDone ? 'anim-chev-l' : 'opacity-0'
          }`}
          aria-hidden="true"
        >
          <polygon
            points="-54,462 101,462 281,642 281,660 -60,926 -60,792 134,636"
            fill="#74967F"
            fillOpacity="0.92"
          />
          <polyline
            points="101,462 281,642 281,660"
            fill="none"
            stroke="#C29B52"
            strokeWidth="2"
          />
        </svg>

        {/* Background Wordmark LOOKMAN ELEC Desktop (Kinetic Split Font + Glass Panes) */}
        <div ref={wmRef} className="hidden md:block hero-wordmark" aria-hidden="true">
          <div
            className={`wm-text-block transition-opacity duration-150 ${
              sliceDone ? 'opacity-100' : 'opacity-0'
            }`}
          >
            <span className="wm-primary">LOOKMAN</span>
            <div className="wm-secondary-row">
              <span className="wm-secondary">ELEC</span>
              <span className="wm-accent-bar" />
            </div>
          </div>

          {!sliceDone && introDone && (
            <div className="absolute inset-0">
              {SLICE_CLIPS.map((clip, i) => (
                <div
                  key={i}
                  style={{
                    clipPath: clip,
                    animationDelay: `${i * 38}ms`,
                  }}
                  className={`wm-text-block absolute inset-0 ${
                    i % 2 === 0 ? 'anim-slice-l' : 'anim-slice-r'
                  }`}
                >
                  <span className="wm-primary">LOOKMAN</span>
                  <div className="wm-secondary-row">
                    <span className="wm-secondary">ELEC</span>
                    <span className="wm-accent-bar" />
                  </div>
                </div>
              ))}
            </div>
          )}

          <div ref={g1Ref} className="wm-glass-1" />
          <div ref={g2Ref} className="wm-glass-2">
            <div className="wm-hatch" />
          </div>
        </div>

        {/* Photographic Luminaires & Dimmer In Front of Wordmark + WebGL Internal Cutaway Reveal */}
        <div
          style={{ top: `${IMG_TOP}px`, height: `${IMG_H}px` }}
          className={`absolute left-0 w-[1440px] pointer-events-none ${
            introDone ? 'anim-model-in' : 'opacity-0'
          }`}
        >
          <img
            src={HERO_MEDIA.portrait}
            alt={HERO_MEDIA.alt}
            referrerPolicy="no-referrer"
            className={`w-full h-full object-cover object-center mix-blend-multiply transition-opacity duration-300 ${
              glReady ? 'opacity-0' : 'opacity-100'
            }`}
          />
          <canvas
            ref={canvasRef}
            className={`absolute inset-0 w-full h-full transition-opacity duration-300 ${
              glReady ? 'opacity-100' : 'opacity-0'
            }`}
          />
        </div>

        {/* Decorative Leader Lines & Crosshairs (Desktop) */}
        <svg
          ref={decoRef}
          viewBox="0 0 1440 900"
          className="hidden md:block absolute inset-0 w-[1440px] h-[900px] pointer-events-none"
          aria-hidden="true"
        >
          {!scaleMetrics.compactTags && (
            <>
              <path
                d="M170 352 H218 L244 374"
                fill="none"
                stroke="#0D110F"
                strokeWidth="1.1"
                strokeOpacity="0.65"
                vectorEffect="non-scaling-stroke"
              />
              <path
                d="M1230 622 H1270 L1296 646"
                fill="none"
                stroke="#0D110F"
                strokeWidth="1.1"
                strokeOpacity="0.65"
                vectorEffect="non-scaling-stroke"
              />
              <line
                x1="282"
                y1="626"
                x2="680"
                y2="520"
                stroke="#C29B52"
                strokeWidth="1.1"
                strokeOpacity="0.65"
                vectorEffect="non-scaling-stroke"
              />
            </>
          )}
          {[
            [264, 83],
            [1150, 480],
            [1288, 608],
          ].map(([cx, cy], idx) => (
            <g key={idx} opacity="0.78">
              <circle
                cx={cx}
                cy={cy}
                r="7"
                fill="none"
                stroke="#0D110F"
                strokeWidth="1.2"
              />
              <line
                x1={cx - 13}
                y1={cy}
                x2={cx + 13}
                y2={cy}
                stroke="#C29B52"
                strokeWidth="1.2"
              />
              <line
                x1={cx}
                y1={cy - 13}
                x2={cx}
                y2={cy + 13}
                stroke="#C29B52"
                strokeWidth="1.2"
              />
            </g>
          ))}
        </svg>

        {/* Interactive Chamfered Hardware Tags with L-Corner Brackets */}
        {!scaleMetrics.compactTags && (
          <div ref={tagsRef} className="absolute inset-0 pointer-events-none">
            <div className="tag-wrap" style={{ left: '52px', top: '340px' }}>
              <span className="tag-brk-tl" aria-hidden="true" />
              <button
                type="button"
                onClick={(e) => openPieceFromTag(KIT_PIECES[0], e)}
                className="hero-tag"
              >
                {KIT_PIECES[0].code}
              </button>
              <span className="tag-brk-br" aria-hidden="true" />
            </div>

            <div className="tag-wrap" style={{ left: '1244px', top: '634px' }}>
              <span className="tag-brk-tl" aria-hidden="true" />
              <button
                type="button"
                onClick={(e) => openPieceFromTag(KIT_PIECES[2], e)}
                className="hero-tag"
              >
                {KIT_PIECES[2].code}
              </button>
              <span className="tag-brk-br" aria-hidden="true" />
            </div>
          </div>
        )}
      </div>

      {/* Clean Rounded Architectural Copy Panel */}
      <div
        ref={cardRef}
        style={
          scaleMetrics.isMobile
            ? { animationDelay: '180ms' }
            : {
                right: `${Math.max(16, 40 * k)}px`,
                bottom: `${Math.max(16, 44 * k)}px`,
                width: `min(calc(100vw - 32px), ${Math.max(270, 404 * k)}px)`,
                animationDelay: '220ms',
              }
        }
        className={`relative md:absolute z-20 mx-3.5 mb-3.5 md:m-0 panel-glass p-4 sm:p-6 ${
          introDone ? 'anim-hud-in' : 'opacity-0'
        }`}
      >
        <div className="flex items-center justify-between gap-3 pb-2.5 mb-2.5 border-b border-[#1B231E]/10">
          <span className="text-[11.5px] font-medium text-[#4E6C58]">
            Éclairage &amp; appareillage · 48 V
          </span>
          <span className="num-soft text-[11.5px] bg-[#74967F]/18 text-[#4E6C58] px-2.5 py-0.5 rounded-full">
            2 700 K
          </span>
        </div>

        <h1 className="font-display font-semibold text-[clamp(21px,2.3vw,30px)] leading-[1.12] tracking-[-0.025em] text-[#1B231E]">
          Architecture lumineuse.
          <br />
          <span className="text-[#4E6C58]">Sauge &amp; laiton brossé.</span>
        </h1>

        <p className="hidden sm:block mt-2 text-[13.5px] leading-[1.5] text-[#536058]">
          Rails magnétiques 48 V, colonnes LED et variateurs rotatifs pour chambres et salons.
        </p>

        <div className="md:hidden mt-3 flex items-center gap-1.5 overflow-x-auto no-scrollbar">
          {KIT_PIECES.map((piece) => (
            <button
              key={piece.id}
              type="button"
              onClick={(e) => openPieceFromTag(piece, e)}
              className="px-2.5 py-1 rounded-full bg-[#EAECE9] border border-[#1B231E]/10 text-[11px] font-medium text-[#1B231E] whitespace-nowrap shrink-0 cursor-pointer"
            >
              {piece.label}
            </button>
          ))}
        </div>

        <div className="mt-3 sm:mt-4 flex items-center gap-2.5">
          <button
            type="button"
            onClick={onExploreShop}
            className="btn-sage flex-1 sm:flex-none min-h-[44px] sm:min-h-0"
          >
            Boutique
          </button>
          <button
            type="button"
            onClick={onExploreConcept}
            className="btn-outline-calm flex-1 sm:flex-none min-h-[44px] sm:min-h-0"
          >
            En place
          </button>
        </div>
      </div>

      {/* Bottom-Left Rounded Hint Panel (Desktop) */}
      <div
        ref={hintRef}
        style={{
          left: `${Math.max(16, 40 * k)}px`,
          bottom: `${Math.max(16, 44 * k)}px`,
          animationDelay: '320ms',
        }}
        className={`hidden md:flex absolute z-20 panel-glass items-center gap-3.5 px-4 py-3 ${
          introDone ? 'anim-hud-in' : 'opacity-0'
        }`}
      >
        <span className="num-soft text-[14px] leading-none px-2.5 py-2 rounded-xl bg-[#74967F]/18 text-[#4E6C58]">
          48 V
        </span>
        <div className="text-[12px] leading-[1.4] text-[#536058]">
          <div className="font-medium text-[#1B231E]">Survolez pour révéler LOOKMAN ELEC</div>
          <div>Cliquez une pièce · Faites défiler</div>
        </div>
      </div>

      {/* Fondu bas : continuité avec la suite de la page. */}
      <div
        aria-hidden="true"
        className="absolute inset-x-0 bottom-0 h-[26vh] z-[15] pointer-events-none bg-gradient-to-b from-transparent via-[#EAECE9]/70 to-[#EAECE9]"
      />

      {/* Floating Hover Tooltip */}
      {tip && (
        <div
          style={tipStyle}
          className="fixed z-40 pointer-events-none transition-opacity duration-150 rounded-xl overflow-hidden shadow-lg border border-[#1B231E]/12"
        >
          <div className="bg-[#F7F8F6] text-[#1B231E] text-[11.5px] font-medium px-3 py-1.5">
            {tip.piece.label}
          </div>
          <div className="bg-[#4E6C58] text-[#F7F8F6] text-[10.5px] font-medium px-3 py-1">
            Voir les caractéristiques →
          </div>
        </div>
      )}

      {/* Interactive Spec Card */}
      {spec && (
        <div
          data-spec-card
          style={specStyle}
          role="dialog"
          aria-label={spec.piece.label}
          className="fixed z-50 w-[286px] panel-glass p-5 anim-sheet-up"
        >
          <div className="flex items-center justify-between gap-3 mb-3 pb-2.5 border-b border-[#1B231E]/10">
            <h2 className="font-display text-[14px] font-semibold text-[#4E6C58]">
              {spec.piece.label}
            </h2>
            <button
              type="button"
              onClick={() => setSpec(null)}
              aria-label="Fermer la fiche"
              className="w-8 h-8 flex items-center justify-center rounded-full bg-[#EAECE9] text-[#536058] hover:text-[#1B231E] transition-colors cursor-pointer"
            >
              ×
            </button>
          </div>
          <ul className="divide-y divide-[#1B231E]/8">
            {spec.piece.specs.map((line, i) => (
              <li
                key={i}
                className="py-2 text-[12.5px] leading-[1.45] text-[#1B231E]"
              >
                {line}
              </li>
            ))}
          </ul>
          <button
            type="button"
            onClick={() => {
              setSpec(null);
              onExploreShop();
            }}
            className="mt-3.5 w-full btn-sage !py-2.5 !text-[12.5px]"
          >
            Voir en boutique
          </button>
        </div>
      )}
    </section>
  );
};
