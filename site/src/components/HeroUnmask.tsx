import HERO_PHOTO from '../assets/images/hero_salon_lokman.jpg';

// Hero = la photo du salon LOKMAN seule, entière (demande du 2026-12-24).
export function HeroUnmask() {
  return (
    <section aria-label="LOKMAN Électrique — éclairage LED" className="w-full bg-[#1B231E]">
      <img
        src={HERO_PHOTO}
        alt="Salon éclairé par LOKMAN : lustre LED, spots, track light, appliques, profilés LED"
        className="block w-full h-auto"
        fetchPriority="high"
      />
    </section>
  );
}
