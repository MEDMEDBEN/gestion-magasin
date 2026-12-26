import { SiteAppearance, useCatalog } from '../data/storefront';
import React, { useEffect, useMemo, useRef, useState } from 'react';
import { HERO_MEDIA, KIT_PIECES, KitPiece } from '../data/catalog';

interface HeroUnmaskProps {
  onExploreShop: () => void;
  onExploreConcept: () => void;
}

interface SpecCardState {
  piece: KitPiece;
  x: number;
  y: number;
}

interface DesktopCallout {
  pieceId: string;
  anchorX: number;
  anchorY: number;
  cardX: number;
  cardY: number;
  lineEndX: number;
  lineEndY: number;
  elbowX?: number;
  elbowY?: number;
  cropX: number;
  cropY: number;
  zoomH: number;
  align: 'left' | 'right';
}

/// Scène 1600 × 900 : la photo y est posée en « cover » (2026-12-24).
const DESK_W = 1600;
const DESK_H = 900;
const LOUPE_SIZE = 46;
const IMG_ASPECT = 16 / 9;

const DESKTOP_CALLOUTS: DesktopCallout[] = [
  { pieceId: 'track-light', anchorX: 462, anchorY: 196, cardX: 66, cardY: 146, lineEndX: 256, lineEndY: 176, elbowX: 356, elbowY: 176, cropX: 0.23, cropY: 0.082, zoomH: 250, align: 'left' },
  { pieceId: 'applique-murale', anchorX: 130, anchorY: 389, cardX: 172, cardY: 286, lineEndX: 172, lineEndY: 316, elbowX: 130, elbowY: 316, cropX: 0.081, cropY: 0.432, zoomH: 205, align: 'left' },
  { pieceId: 'led-profile', anchorX: 330, anchorY: 438, cardX: 486, cardY: 492, lineEndX: 486, lineEndY: 522, elbowX: 410, elbowY: 522, cropX: 0.206, cropY: 0.435, zoomH: 245, align: 'left' },
  { pieceId: 'lustre-led', anchorX: 766, anchorY: 292, cardX: 522, cardY: 112, lineEndX: 696, lineEndY: 146, elbowX: 734, elbowY: 146, cropX: 0.515, cropY: 0.335, zoomH: 240, align: 'left' },
  { pieceId: 'led-lister', anchorX: 1144, anchorY: 204, cardX: 904, cardY: 96, lineEndX: 1084, lineEndY: 126, elbowX: 1114, elbowY: 126, cropX: 0.715, cropY: 0.215, zoomH: 235, align: 'left' },
  { pieceId: 'spot-led', anchorX: 1382, anchorY: 200, cardX: 1338, cardY: 274, lineEndX: 1430, lineEndY: 274, elbowX: 1430, elbowY: 236, cropX: 0.864, cropY: 0.222, zoomH: 330, align: 'right' },
];

const HERO_BENEFITS = [
  'Éclairage sur mesure',
  'Basse consommation',
  'Confort anti-éblouissement',
  'Installation & conseil',
];

const TITLE = 'Boutique d’éclairage & matériel électrique';
const LEAD =
  'Luminaires LED, rails magnétiques 48 V, spots, appliques et profilés — vente en ligne & showroom d’Oran.';

function hitTestPiece(fx: number, fy: number): KitPiece | null {
  for (const piece of KIT_PIECES) {
    const a = piece.area;
    if (a.type === 'rect') {
      if (fx >= a.x1 && fx <= a.x2 && fy >= a.y1 && fy <= a.y2) return piece;
    } else {
      const dx = (fx - a.cx) / a.rx;
      const dy = (fy - a.cy) / a.ry;
      if (dx * dx + dy * dy <= 1) return piece;
    }
  }
  return null;
}

function getPieceById(id: string): KitPiece {
  return KIT_PIECES.find((p) => p.id === id) || KIT_PIECES[0];
}

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

function buildLoupeImgStyle(cropX: number, cropY: number, zoomH: number): React.CSSProperties {
  const bgH = zoomH;
  const bgW = bgH * IMG_ASPECT;
  const half = LOUPE_SIZE * 0.5;
  const left = clamp(half - cropX * bgW, LOUPE_SIZE - bgW, 0);
  const top = clamp(half - cropY * bgH, LOUPE_SIZE - bgH, 0);
  return {
    position: 'absolute',
    width: `${bgW}px`,
    height: `${bgH}px`,
    maxWidth: 'none',
    left: `${left}px`,
    top: `${top}px`,
    pointerEvents: 'none',
    userSelect: 'none',
  };
}

/// HERO (2026-12-24) : la photo du salon avec ses luminaires repérés.
/// Ordinateur : étiquettes à loupe reliées à chaque luminaire, effet de
/// profondeur à la souris. Téléphone : même scène, sur toute la hauteur de
/// l'écran ; la photo glisse seule de gauche à droite (et se fait défiler au
/// doigt) pour montrer tous les luminaires ; texte et boutons en bas.
export const HeroUnmask: React.FC<HeroUnmaskProps> = ({ onExploreShop, onExploreConcept }) => {
  // Textes réglables dans le logiciel (2026-12-26) ; sinon ceux d'origine.
  const hero: SiteAppearance['hero'] = useCatalog().settings.appearance?.hero ?? {};
  const title = hero.title?.trim() || TITLE;
  const lead = hero.lead?.trim() || LEAD;
  // Photo envoyée depuis le logiciel (2026-12-26) : elle remplace la photo du
  // salon ; ses repères de luminaires ne la concernent pas, ils sont masqués.
  const photo = hero.image || HERO_MEDIA.portrait;
  const customPhoto = !!hero.image;
  const customPhotoRef = useRef(customPhoto);
  customPhotoRef.current = customPhoto;
  const callouts = customPhoto ? [] : DESKTOP_CALLOUTS;
  const ownBenefits = (hero.benefits ?? []).map((b) => b.trim()).filter(Boolean);
  const benefits = ownBenefits.length ? ownBenefits : HERO_BENEFITS;
  const stageRef = useRef<HTMLDivElement>(null);
  const sceneBoxRef = useRef<HTMLDivElement>(null);
  const bgPlaneRef = useRef<HTMLDivElement>(null);
  const calloutLayerRef = useRef<HTMLDivElement>(null);
  const panRef = useRef<HTMLDivElement>(null);

  const [introDone, setIntroDone] = useState(false);
  const [loaderGone, setLoaderGone] = useState(false);
  const [activeId, setActiveId] = useState<string | null>(null);
  const [spec, setSpec] = useState<SpecCardState | null>(null);

  const [scaleMetrics, setScaleMetrics] = useState(() => {
    if (typeof window === 'undefined') return { s: 1, fx: 0, fy: 0, isMobile: false };
    const vw = document.documentElement.clientWidth || window.innerWidth;
    const vh = window.innerHeight;
    return { s: 1, fx: 0, fy: 0, isMobile: vw < 768 || vw / Math.max(1, vh) < 1.05 };
  });
  const lastMobWidthRef = useRef<number | null>(null);

  const reducedMotion = useMemo(
    () => typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches,
    [],
  );

  useEffect(() => {
    if (reducedMotion) {
      setIntroDone(true);
      setLoaderGone(true);
      return;
    }
    const t1 = window.setTimeout(() => setIntroDone(true), 380);
    const t2 = window.setTimeout(() => setLoaderGone(true), 1060);
    const failsafe = window.setTimeout(() => {
      setIntroDone(true);
      setLoaderGone(true);
    }, 3000);
    return () => {
      window.clearTimeout(t1);
      window.clearTimeout(t2);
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
      const mobile = vw < 768;
      // Téléphone : la barre d'adresse qui se replie ne relance pas la mise en page.
      if (mobile && lastMobWidthRef.current !== null && Math.abs(vw - lastMobWidthRef.current) < 2) return;
      lastMobWidthRef.current = mobile ? vw : null;

      const portrait = mobile || vw / Math.max(1, vh) < 1.05;
      let s = 1;
      let fx = 0;
      let fy = 0;
      if (portrait) {
        // La scène prend toute la hauteur ; la largeur en trop se fait glisser.
        s = Math.max(stageRef.current?.clientHeight || vh, 560) / DESK_H;
      } else {
        const stageH = Math.max(vh, 520);
        s = Math.max(vw / DESK_W, stageH / DESK_H);
        fx = (vw - DESK_W * s) * 0.5;
        fy = (stageH - DESK_H * s) * 0.5;
      }
      setScaleMetrics({ s, fx, fy, isMobile: portrait });
    };
    computeLayout();
    window.addEventListener('resize', computeLayout);
    window.addEventListener('orientationchange', computeLayout);
    return () => {
      window.removeEventListener('resize', computeLayout);
      window.removeEventListener('orientationchange', computeLayout);
    };
  }, []);

  // Profondeur à la souris (ordinateur) + survol des luminaires.
  useEffect(() => {
    const stage = stageRef.current;
    if (!stage || reducedMotion || scaleMetrics.isMobile) return;

    let targetX = 0;
    let targetY = 0;
    let curX = 0;
    let curY = 0;
    let rafId = 0;
    let lastTs = performance.now();
    let disposed = false;

    const applyDepth = (cx: number, cy: number) => {
      if (bgPlaneRef.current) {
        bgPlaneRef.current.style.transform = `translate3d(${(-cx * 6).toFixed(2)}px, ${(-cy * 4).toFixed(2)}px, 0) scale(1.018)`;
      }
      if (calloutLayerRef.current) {
        calloutLayerRef.current.style.transform = `translate3d(${(-cx * 11).toFixed(2)}px, ${(-cy * 7).toFixed(2)}px, 0)`;
      }
    };

    const tick = (now: number) => {
      if (disposed) return;
      const dt = Math.min(64, now - lastTs);
      lastTs = now;
      const lerp = 1 - Math.exp(-dt / 180);
      curX += (targetX - curX) * lerp;
      curY += (targetY - curY) * lerp;
      applyDepth(curX, curY);
      rafId =
        Math.abs(targetX - curX) > 0.0015 || Math.abs(targetY - curY) > 0.0015 ? requestAnimationFrame(tick) : 0;
    };

    const start = () => {
      if (!rafId) {
        lastTs = performance.now();
        rafId = requestAnimationFrame(tick);
      }
    };

    const handleMove = (e: PointerEvent) => {
      if (e.pointerType !== 'mouse') return;
      const rect = stage.getBoundingClientRect();
      targetX = clamp(((e.clientX - rect.left) / rect.width) * 2 - 1, -1, 1);
      targetY = clamp(((e.clientY - rect.top) / rect.height) * 2 - 1, -1, 1);
      start();

      const target = e.target as HTMLElement;
      if (target.closest('button') || target.closest('[data-spec-card]')) return;
      const cRect = sceneBoxRef.current?.getBoundingClientRect();
      if (cRect && cRect.width > 0 && cRect.height > 0) {
        const hit = customPhotoRef.current ? null : hitTestPiece(
          ((e.clientX - cRect.left) / cRect.width) * DESK_W,
          ((e.clientY - cRect.top) / cRect.height) * DESK_H,
        );
        setActiveId(hit ? hit.id : null);
        stage.style.cursor = hit ? 'pointer' : 'default';
      }
    };

    const handleLeave = () => {
      targetX = 0;
      targetY = 0;
      setActiveId(null);
      stage.style.cursor = 'default';
      start();
    };

    stage.addEventListener('pointermove', handleMove);
    stage.addEventListener('pointerleave', handleLeave);
    return () => {
      disposed = true;
      if (rafId) cancelAnimationFrame(rafId);
      stage.removeEventListener('pointermove', handleMove);
      stage.removeEventListener('pointerleave', handleLeave);
    };
  }, [scaleMetrics.isMobile, reducedMotion]);

  // Téléphone : départ centré sur le lustre, puis va-et-vient lent ; un
  // toucher l'arrête, il reprend après 4 s sans geste (ni défilement).
  useEffect(() => {
    const el = panRef.current;
    if (!el || !scaleMetrics.isMobile) return;
    const max = () => el.scrollWidth - el.clientWidth;
    let pos = clamp(766 * scaleMetrics.s - el.clientWidth / 2, 0, max());
    el.scrollLeft = pos;
    if (reducedMotion) return;
    let dir = 1;
    let rafId = 0;
    let timer = 0;
    let running = false;
    let last = 0;
    const tick = (now: number) => {
      const dt = Math.min(64, now - last);
      last = now;
      pos += dir * dt * 0.028;
      if (pos >= max()) { pos = max(); dir = -1; }
      if (pos <= 0) { pos = 0; dir = 1; }
      el.scrollLeft = pos;
      rafId = requestAnimationFrame(tick);
    };
    const resume = () => {
      pos = el.scrollLeft;
      running = true;
      last = performance.now();
      rafId = requestAnimationFrame(tick);
    };
    const pause = () => {
      running = false;
      cancelAnimationFrame(rafId);
      window.clearTimeout(timer);
      timer = window.setTimeout(resume, 4000);
    };
    // Défilement au doigt (et son élan) : repousse la reprise.
    const onScroll = () => { if (!running) pause(); };
    timer = window.setTimeout(resume, 1400);
    el.addEventListener('pointerdown', pause);
    el.addEventListener('touchstart', pause, { passive: true });
    el.addEventListener('touchmove', pause, { passive: true });
    el.addEventListener('wheel', pause, { passive: true });
    el.addEventListener('scroll', onScroll, { passive: true });
    return () => {
      cancelAnimationFrame(rafId);
      window.clearTimeout(timer);
      el.removeEventListener('pointerdown', pause);
      el.removeEventListener('touchstart', pause);
      el.removeEventListener('touchmove', pause);
      el.removeEventListener('wheel', pause);
      el.removeEventListener('scroll', onScroll);
    };
  }, [scaleMetrics.isMobile, scaleMetrics.s, reducedMotion]);

  // Clic sur la photo : la fiche du luminaire touché (même scène 1600 × 900
  // sur téléphone, la photo y étant aussi en 16:9).
  const handleStageClick = (e: React.MouseEvent<HTMLDivElement>) => {
    const target = e.target as HTMLElement;
    if (target.closest('button') || target.closest('a') || target.closest('[data-spec-card]') || target.closest('[data-hero-copy]')) {
      return;
    }
    const cRect = sceneBoxRef.current?.getBoundingClientRect();
    if (!cRect || cRect.width <= 0 || cRect.height <= 0) return;
    const hit = customPhotoRef.current ? null : hitTestPiece(
      ((e.clientX - cRect.left) / cRect.width) * DESK_W,
      ((e.clientY - cRect.top) / cRect.height) * DESK_H,
    );
    setSpec(hit ? { piece: hit, x: e.clientX, y: e.clientY } : null);
  };

  const openPieceSpec = (piece: KitPiece, e: React.MouseEvent<HTMLButtonElement>) => {
    e.stopPropagation();
    const r = e.currentTarget.getBoundingClientRect();
    setSpec({ piece, x: r.left + r.width * 0.5, y: r.bottom + 8 });
  };

  const specStyle = useMemo(() => {
    if (!spec || typeof window === 'undefined') return undefined;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    if (vw < 768) {
      return { left: '14px', right: '14px', bottom: 'calc(14px + env(safe-area-inset-bottom))', width: 'auto' } as React.CSSProperties;
    }
    const left = Math.min(vw - 308, Math.max(16, spec.x - 144));
    const top = Math.min(vh - 256, Math.max(76, spec.y + 8));
    return { left: `${left}px`, top: `${top}px` } as React.CSSProperties;
  }, [spec]);

  const { isMobile } = scaleMetrics;

  return (
    <section
      ref={stageRef}
      onClick={handleStageClick}
      aria-label="Boutique LOOKMAN ELEC éclairage et matériel électrique"
      className="hero-stage cursor-default bg-white block"
    >
      {!loaderGone && (
        <div aria-hidden="true" className="fixed inset-0 z-50 pointer-events-none flex flex-col">
          {Array.from({ length: 10 }).map((_, idx) => (
            <div
              key={idx}
              style={{ animationDelay: introDone ? `${(idx % 4) * 34}ms` : '0ms' }}
              className={`flex-1 bg-[#0D110F] ${introDone ? (idx % 2 === 0 ? 'anim-strip-l' : 'anim-strip-r') : ''}`}
            />
          ))}
          {!introDone && (
            <div className="absolute inset-0 flex flex-col items-center justify-center gap-3 anim-flicker px-4 text-center">
              <div className="relative">
                <span className="font-display font-extrabold text-[clamp(30px,7vw,68px)] tracking-[0.06em] text-[color:var(--gold)] absolute inset-0 translate-x-[4px] opacity-40 whitespace-nowrap" aria-hidden="true">
                  LOOKMAN ELEC
                </span>
                <span className="font-display font-extrabold text-[clamp(30px,7vw,68px)] tracking-[0.06em] text-[#EEF1ED] relative whitespace-nowrap">
                  LOOKMAN ELEC
                </span>
              </div>
              <span className="mono-soft text-[11px] tracking-[0.22em] text-[color:var(--sage)]">ÉCLAIRAGE ARCHITECTURAL · ORAN</span>
            </div>
          )}
          <div
            className="absolute bottom-0 left-0 right-0 h-[3px] bg-gradient-to-r from-[color:var(--sage)] via-[color:var(--gold)] to-[color:var(--gold-bright)] origin-left transition-transform duration-300"
            style={{ transform: introDone ? 'scaleX(1)' : 'scaleX(0.75)' }}
          />
        </div>
      )}

      <>
          <div
            ref={panRef}
            className={`absolute inset-0 z-[5] ${isMobile ? 'overflow-x-auto overflow-y-hidden no-scrollbar [touch-action:pan-x_pan-y]' : ''}`}
          >
            <div className="relative h-full" style={isMobile ? { width: `${DESK_W * scaleMetrics.s}px` } : undefined}>
            <div className="hero-frame" style={{ transform: `translate(${scaleMetrics.fx}px, ${scaleMetrics.fy}px) scale(${scaleMetrics.s})` }}>
              <div ref={sceneBoxRef} className={`relative w-[1600px] h-[900px] overflow-hidden ${introDone ? 'anim-model-in' : 'opacity-0'}`}>
                <div ref={bgPlaneRef} className="absolute inset-0 w-full h-full will-change-transform" style={{ transform: 'translate3d(0px, 0px, 0px) scale(1.018)' }}>
                  <img src={photo} alt={customPhoto ? title : HERO_MEDIA.alt} className="w-full h-full object-cover object-center" />
                </div>

                <div ref={calloutLayerRef} className="absolute inset-0 w-full h-full pointer-events-none will-change-transform z-[12]" style={{ transform: 'translate3d(0px, 0px, 0px)' }}>
                  <svg viewBox={`0 0 ${DESK_W} ${DESK_H}`} aria-hidden="true" className="absolute inset-0 w-full h-full pointer-events-none">
                    {callouts.map((c) => {
                      const isActive = activeId === c.pieceId || spec?.piece.id === c.pieceId;
                      const points =
                        c.elbowX !== undefined && c.elbowY !== undefined
                          ? `${c.lineEndX},${c.lineEndY} ${c.elbowX},${c.elbowY} ${c.anchorX},${c.anchorY}`
                          : `${c.lineEndX},${c.lineEndY} ${c.anchorX},${c.anchorY}`;
                      return (
                        <g key={c.pieceId}>
                          <polyline points={points} fill="none" stroke={isActive ? 'rgba(255, 224, 128, 0.36)' : 'rgba(13, 17, 15, 0.24)'} strokeWidth={isActive ? '4.5' : '3.2'} />
                          <polyline points={points} fill="none" stroke={isActive ? 'rgba(255, 240, 178, 0.98)' : 'rgba(240, 212, 141, 0.85)'} strokeWidth={isActive ? '1.8' : '1.35'} />
                          <circle cx={c.anchorX} cy={c.anchorY} r={isActive ? '13' : '10'} fill={isActive ? 'rgba(255, 228, 140, 0.34)' : 'rgba(223, 192, 124, 0.22)'} />
                          <circle cx={c.anchorX} cy={c.anchorY} r="6.5" fill="rgba(13, 17, 15, 0.68)" stroke={isActive ? '#FFF3BC' : 'rgba(240, 212, 141, 0.96)'} strokeWidth="1.5" />
                          <circle cx={c.anchorX} cy={c.anchorY} r="2.6" fill="#FFF5C8" />
                        </g>
                      );
                    })}
                  </svg>

                  {callouts.map((c) => {
                    const piece = getPieceById(c.pieceId);
                    const isActive = activeId === piece.id || spec?.piece.id === piece.id;
                    return (
                      <button
                        key={c.pieceId}
                        type="button"
                        onMouseEnter={() => setActiveId(piece.id)}
                        onMouseLeave={() => setActiveId(null)}
                        onFocus={() => setActiveId(piece.id)}
                        onBlur={() => setActiveId(null)}
                        onClick={(e) => openPieceSpec(piece, e)}
                        style={{
                          left: `${c.cardX}px`,
                          top: `${c.cardY}px`,
                          backgroundColor: isActive ? 'rgba(13, 17, 15, 0.94)' : 'rgba(13, 17, 15, 0.84)',
                          borderColor: isActive ? 'rgba(240, 212, 141, 0.95)' : 'rgba(194, 155, 82, 0.56)',
                          WebkitBackdropFilter: 'blur(12px)',
                          backdropFilter: 'blur(12px)',
                          boxShadow: isActive ? '0 14px 28px -10px rgba(13, 17, 15, 0.55)' : '0 10px 22px -12px rgba(13, 17, 15, 0.44)',
                        }}
                        className={`pointer-events-auto absolute flex items-center gap-2.5 p-1.5 rounded-full border transition-all duration-200 cursor-pointer ${
                          c.align === 'right' ? 'flex-row-reverse pl-4 pr-1.5' : 'pr-4 pl-1.5'
                        } ${isActive ? '-translate-y-0.5' : ''}`}
                      >
                        <span
                          style={{ width: `${LOUPE_SIZE}px`, height: `${LOUPE_SIZE}px`, borderColor: isActive ? 'rgba(240, 212, 141, 0.95)' : 'rgba(223, 192, 124, 0.65)' }}
                          className="relative rounded-full overflow-hidden border shrink-0 bg-[color:var(--ink)]"
                          aria-hidden="true"
                        >
                          <img src={HERO_MEDIA.portrait} alt="" style={buildLoupeImgStyle(c.cropX, c.cropY, c.zoomH)} />
                        </span>
                        <span className={`flex flex-col leading-tight ${c.align === 'right' ? 'text-right' : 'text-left'}`}>
                          <span className="font-display text-[12.5px] font-semibold tracking-[0.01em] text-[color:var(--surface)] whitespace-nowrap">{piece.label}</span>
                          <span className="text-[10.5px] text-[color:var(--gold-bright)] whitespace-nowrap mt-0.5">{piece.code}</span>
                        </span>
                      </button>
                    );
                  })}
                </div>
              </div>
            </div>
            </div>
          </div>

          <div
            aria-hidden="true"
            style={{
              background:
                // Voile plus doux (2026-12-24) : la photo reste visible en bas.
                'linear-gradient(to top, rgba(255, 255, 255, 0.82) 0%, rgba(255, 255, 255, 0.5) 38%, rgba(255, 255, 255, 0.14) 72%, rgba(255, 255, 255, 0) 100%)',
            }}
            className={`absolute inset-x-0 bottom-0 pointer-events-none z-[12] ${isMobile ? 'h-[44%]' : 'h-[26%]'}`}
          />

          <div className="absolute inset-x-0 bottom-[calc(18px+env(safe-area-inset-bottom))] md:bottom-4 lg:bottom-6 z-[20] px-5 sm:px-10 pointer-events-none">
            <div data-hero-copy className={`pointer-events-auto max-w-[820px] mx-auto text-center flex flex-col items-center [text-shadow:0_1px_14px_rgba(255,255,255,0.85)] ${introDone ? 'anim-hud-in' : 'opacity-0'}`}>
              {isMobile && (
                <p className="mb-2 px-3 py-1 rounded-full bg-[#0D110F]/75 text-[10.5px] tracking-[0.08em] text-[#F0D48D] [text-shadow:none]">
                  {customPhoto ? '← Faites glisser la photo →' : '← Faites glisser la photo · touchez un luminaire →'}
                </p>
              )}
              <h1 className="font-display font-semibold text-[clamp(23px,2.5vw,36px)] leading-[1.08] tracking-[-0.025em] text-[color:var(--ink)]">{title}</h1>
              <p className="mt-1.5 text-[14px] lg:text-[15px] leading-[1.48] text-[color:var(--ink)] max-w-[64ch]">{lead}</p>
              <div className="mt-4 flex items-center justify-center gap-3 w-full max-w-[340px] md:w-auto md:max-w-none">
                <button
                  type="button"
                  onClick={onExploreShop}
                  style={{ boxShadow: '0 10px 24px -8px rgba(30, 51, 40, 0.55), 0 0 0 1px rgba(223, 192, 124, 0.45)' }}
                  className="btn-sage flex-1 md:flex-none min-h-[46px] md:min-h-0"
                >
                  {hero.primaryButton?.trim() || 'Boutique'}
                </button>
                <button type="button" onClick={onExploreConcept} style={{ boxShadow: '0 8px 20px -10px rgba(27, 35, 30, 0.2)' }} className="btn-outline-calm flex-1 md:flex-none min-h-[46px] md:min-h-0">
                  {hero.secondaryButton?.trim() || 'À propos'}
                </button>
              </div>
              <div className="mt-3.5 flex flex-wrap items-center justify-center gap-x-3 gap-y-1 text-[11.5px] md:text-[12px] text-[color:var(--mid)]">
                {benefits.map((label, idx) => (
                  <React.Fragment key={label}>
                    {idx > 0 && (
                      <span aria-hidden="true" className="text-[color:var(--gold)]">
                        ·
                      </span>
                    )}
                    <span className="whitespace-nowrap">{label}</span>
                  </React.Fragment>
                ))}
              </div>
            </div>
          </div>
      </>

      {spec && (
        <div data-spec-card style={specStyle} role="dialog" aria-label={spec.piece.label} className="fixed z-50 w-[288px] panel-glass p-5 anim-sheet-up">
          <div className="flex items-center justify-between gap-3 mb-3 pb-2.5 border-b border-[color:var(--ink)]/10">
            <div className="min-w-0">
              <h2 className="font-display text-[15px] font-semibold text-[color:var(--ink)] truncate">{spec.piece.label}</h2>
              <p className="text-[11.5px] font-medium text-[color:var(--sage-deep)]">{spec.piece.code}</p>
            </div>
            <button
              type="button"
              onClick={() => setSpec(null)}
              aria-label="Fermer la fiche"
              className="w-8 h-8 flex items-center justify-center rounded-full bg-[color:var(--bg)] text-[color:var(--mid)] hover:text-[color:var(--ink)] transition-colors cursor-pointer shrink-0"
            >
              ×
            </button>
          </div>
          <ul className="divide-y divide-[color:var(--ink)]/8">
            {spec.piece.specs.map((line, i) => (
              <li key={i} className="py-2 text-[12.5px] leading-[1.45] text-[color:var(--ink)]">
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
