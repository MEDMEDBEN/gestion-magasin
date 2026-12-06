import React, { useState } from 'react';
import {
  ARTICLE_CHAPTERS,
  ARTICLE_MEDIA,
  MATERIAL_SPECS,
} from '../data/catalog';

interface ArticlePageProps {
  onGoShop: () => void;
}

export const ArticlePage: React.FC<ArticlePageProps> = ({ onGoShop }) => {
  const [selectedMatId, setSelectedMatId] = useState(MATERIAL_SPECS[0].id);
  const [expandedChapters, setExpandedChapters] = useState<Record<string, boolean>>({});
  const currentMat =
    MATERIAL_SPECS.find((m) => m.id === selectedMatId) || MATERIAL_SPECS[0];

  const toggleChapter = (idx: string) => {
    setExpandedChapters((prev) => ({ ...prev, [idx]: !prev[idx] }));
  };

  return (
    <article
      id="journal"
      className="py-10 sm:py-16 px-4 sm:px-10 mx-auto max-w-[1160px] w-full overflow-x-clip"
    >
      <header className="max-w-[760px] mb-8 sm:mb-10">
        <div className="flex flex-wrap items-center gap-2 text-[12px] text-[#4E6C58] font-medium">
          <span>Architecture lumineuse</span>
          <span aria-hidden="true">·</span>
          <span>Atelier d’Oran</span>
        </div>

        <h2 className="mt-2 font-display font-semibold text-[clamp(26px,3.4vw,42px)] leading-[1.1] tracking-[-0.025em] text-[#1B231E]">
          Matières &amp; ingénierie électrique
        </h2>

        <p className="mt-3 text-[15px] sm:text-[16px] leading-[1.6] text-[#536058]">
          Sauge minérale et laiton usiné conçus pour offrir un confort visuel mesurable.
        </p>
      </header>

      <figure className="mb-10 sm:mb-14">
        <div className="relative rounded-3xl overflow-hidden border border-[#1B231E]/10 bg-[#EAECE9] aspect-[16/9]">
          <img loading="lazy" decoding="async"
            src={ARTICLE_MEDIA.atelier}
            alt="Banc d’essai lumineux Lookman Elec en sauge minérale et laiton brossé"
            referrerPolicy="no-referrer"
            className="w-full h-full object-cover"
          />
        </div>
        <figcaption className="mt-2.5 text-[12px] text-[#536058]">
          Fig. 01 — Banc d’essai · Sauge #74967F &amp; Laiton CuZn37
        </figcaption>
      </figure>

      <div className="space-y-8 sm:space-y-14">
        {ARTICLE_CHAPTERS.map((ch) => {
          const isOpen = !!expandedChapters[ch.index];
          return (
            <section
              key={ch.index}
              className="grid grid-cols-1 lg:grid-cols-12 gap-6 sm:gap-10 items-start pt-6 sm:pt-8 border-t border-[#1B231E]/10"
            >
              <div className="lg:col-span-7 space-y-3 sm:space-y-4">
                <div className="flex items-baseline gap-2.5 sm:gap-3">
                  <span className="num-soft text-[16px] sm:text-[18px] text-[#C29B52] leading-none">
                    {ch.index}
                  </span>
                  <h3 className="font-display text-[clamp(20px,2.3vw,26px)] font-semibold leading-[1.18] tracking-[-0.02em] text-[#1B231E]">
                    {ch.title}
                  </h3>
                </div>

                <p className="text-[14.5px] sm:text-[15.5px] font-medium leading-[1.58] text-[#1B231E]">
                  {ch.standfirst}
                </p>

                <div className={`${isOpen ? 'block' : 'hidden'} md:block space-y-3`}>
                  {ch.paragraphs.map((p, idx) => (
                    <p
                      key={idx}
                      className="text-[14px] sm:text-[15px] leading-[1.62] text-[#536058]"
                    >
                      {p}
                    </p>
                  ))}
                </div>

                <button
                  type="button"
                  onClick={() => toggleChapter(ch.index)}
                  className="md:hidden inline-flex items-center min-h-[40px] font-display text-[13px] font-medium text-[#4E6C58] underline underline-offset-4 decoration-[#C29B52] cursor-pointer"
                >
                  {isOpen ? 'Réduire' : 'Lire les détails techniques'}
                </button>
              </div>

              <aside className="lg:col-span-5 panel-glass p-5 sm:p-6">
                <div className="flex items-center justify-between gap-2 pb-3 border-b border-[#1B231E]/10">
                  <span className="text-[12px] font-medium text-[#4E6C58]">
                    {ch.calloutTitle}
                  </span>
                  <span aria-hidden="true" className="w-2 h-2 rounded-full bg-[#C29B52]" />
                </div>

                <dl className="divide-y divide-[#1B231E]/8 mt-1">
                  {ch.calloutMetrics.map((m) => (
                    <div
                      key={m.label}
                      className="py-2.5 sm:py-3 flex items-baseline justify-between gap-4"
                    >
                      <dt className="text-[13px] text-[#536058]">{m.label}</dt>
                      <dd className="num-soft text-[14px] text-[#1B231E]">
                        {m.value}
                      </dd>
                    </div>
                  ))}
                </dl>
              </aside>
            </section>
          );
        })}
      </div>

      {/* Comparateur de matières en panneau doux sauge */}
      <section className="mt-10 sm:mt-16 panel-dark-sage p-5 sm:p-9">
        <div className="flex flex-col md:flex-row md:items-center justify-between gap-4 sm:gap-6 pb-5 sm:pb-6 border-b border-white/12">
          <div>
            <p className="text-[12px] font-medium text-[#DFC07C]">
              Matières · Atelier d’Oran
            </p>
            <h3 className="mt-1 font-display text-[20px] sm:text-[24px] font-semibold tracking-[-0.02em] text-[#EEF1ED]">
              Laiton, Aluminium &amp; Opalin
            </h3>
          </div>

          <div className="flex items-center gap-2 overflow-x-auto no-scrollbar max-w-full">
            {MATERIAL_SPECS.map((mat) => {
              const active = mat.id === selectedMatId;
              return (
                <button
                  key={mat.id}
                  type="button"
                  onClick={() => setSelectedMatId(mat.id)}
                  className={`inline-flex items-center gap-2 px-4 min-h-[40px] sm:min-h-0 sm:py-2 rounded-full border font-display text-[12.5px] font-medium transition-colors cursor-pointer whitespace-nowrap shrink-0 ${
                    active
                      ? 'bg-[#DFC07C] text-[#1B231E] border-[#DFC07C]'
                      : 'bg-white/8 text-[#CBD7CE] border-white/15 hover:bg-white/14'
                  }`}
                >
                  <span
                    className="w-2.5 h-2.5 rounded-full border border-black/20"
                    style={{ backgroundColor: mat.swatch }}
                    aria-hidden="true"
                  />
                  {mat.name}
                </button>
              );
            })}
          </div>
        </div>

        <div className="mt-6 grid grid-cols-1 md:grid-cols-12 gap-6 items-center">
          <div className="md:col-span-7 space-y-2">
            <p className="text-[12px] font-medium text-[#DFC07C]">
              {currentMat.origin}
            </p>
            <h4 className="font-display text-[20px] font-semibold text-[#EEF1ED]">
              {currentMat.name}
            </h4>
            <p className="text-[14px] leading-[1.6] text-[#CBD7CE]">
              {currentMat.description}
            </p>
          </div>

          <div className="md:col-span-5 grid grid-cols-3 gap-3 sm:gap-4 pt-4 md:pt-0 border-t border-white/10 md:border-t-0 md:border-l md:border-white/10 md:pl-8">
            {currentMat.stats.map((st) => (
              <div key={st.label}>
                <div className="num-soft text-[17px] sm:text-[19px] text-[#DFC07C] leading-none">
                  {st.value}
                </div>
                <div className="mt-1.5 text-[11.5px] text-[#CBD7CE]">
                  {st.label}
                </div>
              </div>
            ))}
          </div>
        </div>

        <div className="mt-6 pt-5 border-t border-white/10 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
          <span className="text-[12px] text-[#CBD7CE]">
            Garantie 8 ans laiton · 5 ans LED
          </span>
          <button type="button" onClick={onGoShop} className="btn-gold w-full sm:w-auto min-h-[44px]">
            Voir le catalogue
          </button>
        </div>
      </section>
    </article>
  );
};
