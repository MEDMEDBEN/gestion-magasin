import HERO_PHOTO from '../assets/images/hero_salon_lokman.jpg';

/// Luminaire repéré sur la photo de l'accueil (2026-12-24). `area` : zone
/// cliquable dans la scène 1600 × 900 (photo en « cover »).
export interface KitPiece {
  id: string;
  label: string;
  code: string;
  specs: string[];
  area:
    | { type: 'rect'; x1: number; y1: number; x2: number; y2: number }
    | { type: 'ellipse'; cx: number; cy: number; rx: number; ry: number };
}

export type CategoryKey =
  | 'Suspensions'
  | 'Appliques'
  | 'Lampes à poser'
  | 'Spots'
  | 'Appareillage';

export interface Product {
  id: string;
  name: string;
  /// Libre depuis la liaison au logiciel (les catégories du site s'y gèrent).
  category: CategoryKey | string;
  /// Prix affiché, en DINARS (après promo éventuelle).
  price: number;
  /// Prix avant promo (barré), en dinars.
  oldPrice?: number;
  promoPercent?: number;
  badges?: string[];
  /// Toutes les photos ; `image` = la principale.
  images?: string[];
  /// Couleurs / finitions de la fiche (sinon, les finitions par défaut).
  variants?: { name: string; hex: string; image: string | null }[];
  /// Produits associés (ids).
  related?: string[];
  lm: number;
  k: number;
  image: string;
  finish: string;
  palette: [string, string, string];
  summary: string;
  metrics: { label: string; value: string }[];
  articleExcerpt: string;
}

export interface ArticleChapter {
  index: string;
  title: string;
  standfirst: string;
  paragraphs: string[];
  calloutTitle: string;
  calloutMetrics: { label: string; value: string }[];
  image?: string;
  imageCaption?: string;
}

export interface MaterialSpec {
  id: string;
  name: string;
  swatch: string;
  origin: string;
  description: string;
  stats: { label: string; value: string }[];
}

export const HERO_MEDIA = {
  portrait: HERO_PHOTO,
  alt: 'Salon éclairé par LOKMAN : lustre LED à anneaux cristal, rails Track Light, spots encastrés, appliques murales et profilés LED',
};

export const KIT_PIECES: KitPiece[] = [
  {
    id: 'lustre-led',
    label: 'Lustre LED',
    code: 'Anneaux cristal · doré',
    specs: [
      'Double anneau cristal et métal doré',
      'Pièce maîtresse au-dessus du salon',
      'Lumière chaude, sans éblouissement',
    ],
    area: { type: 'ellipse', cx: 857, cy: 285, rx: 160, ry: 120 },
  },
  {
    id: 'track-light',
    label: 'Track Light',
    code: 'Rail magnétique 48 V',
    specs: [
      'Spots orientables sur rail magnétique',
      'Met en valeur murs, tableaux et vitrines',
      'Se déplacent et s’ajoutent sans travaux',
    ],
    area: { type: 'rect', x1: 340, y1: 40, x2: 600, y2: 350 },
  },
  {
    id: 'applique-murale',
    label: 'Applique murale',
    code: 'Laiton · haut / bas',
    specs: [
      'Faisceau vers le haut et vers le bas',
      'Ambiance douce pour salons et couloirs',
      'Finition dorée assortie au lustre',
    ],
    area: { type: 'rect', x1: 90, y1: 310, x2: 165, y2: 470 },
  },
  {
    id: 'led-profile',
    label: 'LED Profile',
    code: 'Profilé aluminium',
    specs: [
      'Ligne de lumière continue',
      'Encastré dans le mur ou le plafond',
      'Diffuseur opale, sans points lumineux',
    ],
    area: { type: 'rect', x1: 295, y1: 240, x2: 350, y2: 610 },
  },
  {
    id: 'led-lister',
    label: 'LED Lister',
    code: 'Éclairage indirect',
    specs: [
      'Ruban LED caché dans le faux plafond',
      'Lumière indirecte qui agrandit la pièce',
      'Compatible variateur selon le modèle',
    ],
    area: { type: 'ellipse', cx: 1144, cy: 204, rx: 70, ry: 45 },
  },
  {
    id: 'spot-led',
    label: 'Spot LED',
    code: 'Encastré plafond',
    specs: [
      'Spot rond encastré, discret',
      'Éclairage général uniforme',
      'Basse consommation, longue durée',
    ],
    area: { type: 'ellipse', cx: 1382, cy: 200, rx: 48, ry: 36 },
  },
];

export const ARTICLE_MEDIA = {
  atelier: '/src/assets/images/article_atelier_sage_1796037657877.jpg',
  detailOr: '/src/assets/images/article_detail_or_1796037658957.jpg',
  appareillage: '/src/assets/images/prod_appareillage_sauge_1796038068893.jpg',
};

export const ROOM_CAROUSEL = [
  {
    id: 'chambre-beton',
    productId: 'halo-ix',
    index: '01',
    room: 'Chambre',
    tag: 'Suite béton & sauge',
    title: 'Suspension chevet & variateur mural',
    utility:
      'Éclairage ciblé sans fil apparent en tête de lit, piloté par variateur rotatif en laiton.',
    metric: '2 700 K · IRC 97',
    image: '/src/assets/images/carousel_chambre_moderne_1796051421698.jpg',
  },
  {
    id: 'salon-rail',
    productId: 'rail-noir',
    index: '02',
    room: 'Salon',
    tag: 'Salon architecture moderne',
    title: 'Rail 48 V & colonne lumineuse',
    utility:
      'Spots magnétiques orientables sans outil et colonne verticale pour structurer les volumes du séjour.',
    metric: '48 V · 1 400 lm',
    image: '/src/assets/images/carousel_salon_moderne_1796051422868.jpg',
  },
  {
    id: 'suite-nuit',
    productId: 'tablette',
    index: '03',
    room: 'Chambre',
    tag: 'Chambre & dressing',
    title: 'Applique linéaire & commande sauge',
    utility:
      'Lumière rasante homogène sur cloison sauge minérale avec variation douce de 1 % à 100 %.',
    metric: '5 → 400 W · DALI',
    image: '/src/assets/images/carousel_suite_nuit_1796051422660.jpg',
  },
  {
    id: 'salon-calcaire',
    productId: 'equerre',
    index: '04',
    room: 'Salon',
    tag: 'Salon pierre claire',
    title: 'Éclairage indirect & coin lecture',
    utility:
      'Bras orientables en laiton brossé et lumière chaude 2 700 K pour une ambiance reposante.',
    metric: '2 700 K · UGR < 13',
    image: '/src/assets/images/scene_salon_1796001342916.jpg',
  },
  {
    id: 'salon-galerie',
    productId: 'rail-noir',
    index: '05',
    room: 'Salon',
    tag: 'Séjour modulaire 48 V',
    title: 'Réseau magnétique multi-scènes',
    utility:
      'Trois scènes mémorisées pour adapter instantanément l’intensité entre réception et détente.',
    metric: '3 Scènes · 50 000 h',
    image: '/src/assets/images/concept_systeme_rail_1796050748791.jpg',
  },
  {
    id: 'salon-table',
    productId: 'meridien',
    index: '06',
    room: 'Salon',
    tag: 'Salle à manger',
    title: 'Suspension linéaire Méridien',
    utility:
      'Diffusion uniforme sur toute la longueur de la table sans aucun éblouissement dans le champ visuel.',
    metric: '4 200 lm · 3 000 K',
    image: '/src/assets/images/scene_table_1796001343265.jpg',
  },
] as const;

export const CONCEPT_SHOWCASES = ROOM_CAROUSEL;

export const CONCEPT_PILLARS = [
  {
    num: '01',
    title: 'Modularité 48 V',
    text: 'Clipsez et orientez vos spots magnétiques sur le rail sans couper le courant.',
  },
  {
    num: '02',
    title: 'Variation fluide',
    text: 'Réglage progressif de 1 % à 100 % par molette laiton, sans scintillement.',
  },
  {
    num: '03',
    title: 'Installation standard',
    text: 'Boîtiers encastrés 50 mm compatibles Phase, DALI et domotique KNX.',
  },
] as const;

export const FREE_SHIP_DA = 180000;

export const formatDA = (n: number): string =>
  `${new Intl.NumberFormat('fr-FR').format(Math.round(n))} DA`;

const IMG = {
  haloIx: '/src/assets/images/prod_halo_ix_1796001342893.jpg',
  monolithe: '/src/assets/images/prod_monolithe_1796001345359.jpg',
  solstice: '/src/assets/images/prod_solstice_1796001345193.jpg',
  oracle: '/src/assets/images/prod_oracle_1796001854114.jpg',
  colonneVii: '/src/assets/images/prod_colonne_vii_1796001854705.jpg',
  constellation: '/src/assets/images/prod_constellation_1796001854945.jpg',
  faille: '/src/assets/images/prod_faille_1796001855122.jpg',
  puits: '/src/assets/images/prod_puits_1796001856066.jpg',
  railNoir: '/src/assets/images/prod_rail_noir_1796001856751.jpg',
  appliqueSauge: '/src/assets/images/prod_applique_sauge_1796037656948.jpg',
  appareillageSauge: '/src/assets/images/prod_appareillage_sauge_1796038068893.jpg',
  heroLuminaire: '/src/assets/images/hero_luminaire_sauge_1796038067465.jpg',
  salon: '/src/assets/images/scene_salon_1796001342916.jpg',
  table: '/src/assets/images/scene_table_1796001343265.jpg',
  couloir: '/src/assets/images/scene_couloir_1796001343841.jpg',
  atelier: '/src/assets/images/article_atelier_sage_1796037657877.jpg',
  detailOr: '/src/assets/images/article_detail_or_1796037658957.jpg',
};

export const PRODUCTS: Product[] = [
  {
    id: 'halo-ix',
    name: 'Halo IX',
    category: 'Suspensions',
    price: 268000,
    lm: 2400,
    k: 2700,
    image: IMG.haloIx,
    finish: 'Laiton brossé · Câbles invisibles',
    palette: ['#C29B52', '#74967F', '#1B231E'],
    summary:
      'Un anneau de laiton de 92 cm suspendu à trois câbles invisibles. Le diffuseur regarde vers le haut : la pièce est éclairée par son propre plafond.',
    metrics: [
      { label: 'Diamètre', value: '920 mm' },
      { label: 'Flux lumineux', value: '2 400 lm' },
      { label: 'Température', value: '2 700 K · IRC 97' },
      { label: 'Puissance', value: '32 W · DALI' },
    ],
    articleExcerpt:
      'Halo IX supprime tout éblouissement direct (UGR < 10) en projetant la lumière sur la dalle claire, diffusée doucement sur l’ensemble du séjour.',
  },
  {
    id: 'monolithe',
    name: 'Monolithe',
    category: 'Appliques',
    price: 124000,
    lm: 980,
    k: 2700,
    image: IMG.monolithe,
    finish: 'Laiton fraisé · Fente 2 mm',
    palette: ['#C29B52', '#536058', '#1B231E'],
    summary:
      'Une barre pleine, fraisée dans un seul bloc. La lumière ne sort que par une fente de 2 mm qui court sur toute la longueur — une ligne, pas une lampe.',
    metrics: [
      { label: 'Longueur', value: '760 mm' },
      { label: 'Flux lumineux', value: '980 lm' },
      { label: 'Température', value: '2 700 K · IRC 98' },
      { label: 'Indice', value: '14 W · IP44' },
    ],
    articleExcerpt:
      'Usinée sans aucune vis apparente, Monolithe rase l’enduit minéral ou les panneaux sauge et révèle le grain du mur sans source visible.',
  },
  {
    id: 'solstice',
    name: 'Solstice',
    category: 'Lampes à poser',
    price: 96000,
    lm: 620,
    k: 2200,
    image: IMG.appliqueSauge,
    finish: 'Sauge minérale · Arc en laiton brossé',
    palette: ['#74967F', '#C29B52', '#EAECE9'],
    summary:
      'Une architecture équilibrée de sauge mate et de laiton cintré sur travertin. À pleine intensité elle éclaire la table ; au plus bas elle garde un cœur ambré.',
    metrics: [
      { label: 'Hauteur', value: '412 mm' },
      { label: 'Flux lumineux', value: '620 lm' },
      { label: 'Température', value: '2 200 K · IRC 97' },
      { label: 'Commande', value: '9 W · Tactile' },
    ],
    articleExcerpt:
      'Dessinée pour accompagner les bureaux et consoles en pierre claire, Solstice associe un abat-jour sauge mat à un réflecteur intérieur doré.',
  },
  {
    id: 'tablette',
    name: 'Tablette',
    category: 'Appareillage',
    price: 62000,
    lm: 0,
    k: 0,
    image: IMG.appareillageSauge,
    finish: 'Platine laiton doré · Enduit sauge',
    palette: ['#C29B52', '#74967F', '#DFC07C'],
    summary:
      'Un variateur rotatif poussé-tourné dont la molette est tournée dans la masse. Le cran de mise en marche se sent sous le pouce avant de s’entendre.',
    metrics: [
      { label: 'Format', value: '86 × 86 mm' },
      { label: 'Molette', value: 'Ø 34 mm laiton' },
      { label: 'Charge', value: '5 → 400 W' },
      { label: 'Norme', value: 'NF C 15-100' },
    ],
    articleExcerpt:
      'Encastrée à fleur dans les cloisons peintes en sauge #74967F, la platine Tablette mémorise trois niveaux d’intensité et pilote la variation de phase ou 0-10 V.',
  },
  {
    id: 'oracle',
    name: 'Oracle',
    category: 'Appareillage',
    price: 48000,
    lm: 0,
    k: 0,
    image: IMG.oracle,
    finish: 'Laiton massif 4 mm · Témoin ambre',
    palette: ['#C29B52', '#1B231E', '#DFC07C'],
    summary:
      'Platine de commande en laiton massif de 4 mm, chanfreinée et brossée au grain fin. Le clic mécanique a été accordé à l’oreille : un son sec, bas, sans rebond.',
    metrics: [
      { label: 'Format', value: '86 × 86 mm' },
      { label: 'Épaisseur', value: '4 mm massif' },
      { label: 'Protocole', value: 'Phase / KNX' },
      { label: 'Charge', value: '400 W / voie' },
    ],
    articleExcerpt:
      'Oracle transforme le geste quotidien d’allumage en un contact mécanique franc et silencieux, conçu pour durer plusieurs décennies.',
  },
  {
    id: 'colonne-vii',
    name: 'Colonne VII',
    category: 'Lampes à poser',
    price: 138000,
    lm: 740,
    k: 2700,
    image: IMG.colonneVii,
    finish: 'Laiton cannelé · Socle pierre noire',
    palette: ['#C29B52', '#1B231E', '#74967F'],
    summary:
      'Une colonne cannelée de 58 cm qui n’éclaire que vers le bas. Posée sur une console, elle dessine un disque net et laisse le mur dans une pénombre calme.',
    metrics: [
      { label: 'Hauteur', value: '580 mm' },
      { label: 'Flux lumineux', value: '740 lm' },
      { label: 'Faisceau', value: '34° · 2 700 K' },
      { label: 'Poids', value: '4,6 kg' },
    ],
    articleExcerpt:
      'Ses cannelures verticales captent la lumière rasante tout en dirigeant 100 % du faisceau vers le plateau de la console.',
  },
  {
    id: 'constellation',
    name: 'Constellation',
    category: 'Suspensions',
    price: 412000,
    lm: 3600,
    k: 2700,
    image: IMG.constellation,
    finish: 'Verre fumé · Tiges laiton doré',
    palette: ['#C29B52', '#536058', '#EAECE9'],
    summary:
      'Neuf globes de verre fumé tenus par un réseau de tiges en laiton. Chaque globe se règle individuellement pour composer une géométrie apaisée.',
    metrics: [
      { label: 'Emprise', value: '1 180 × 860 mm' },
      { label: 'Flux lumineux', value: '3 600 lm' },
      { label: 'Température', value: '2 700 K · IRC 97' },
      { label: 'Puissance', value: '54 W · 9 globes' },
    ],
    articleExcerpt:
      'Pensée pour les grands volumes à double hauteur, Constellation suspended neuf sources douces sans masse visuelle opaque.',
  },
  {
    id: 'faille',
    name: 'Faille',
    category: 'Appliques',
    price: 88000,
    lm: 420,
    k: 2200,
    image: IMG.faille,
    finish: 'Laiton & bronze décalés',
    palette: ['#C29B52', '#536058', '#1B231E'],
    summary:
      'Deux plaques décalées qui ne se touchent pas. La lumière s’échappe par l’intervalle vertical et rase le mur — on lit la texture, jamais la LED.',
    metrics: [
      { label: 'Dimensions', value: '340 × 118 mm' },
      { label: 'Flux lumineux', value: '420 lm' },
      { label: 'Température', value: '2 200 K · IRC 98' },
      { label: 'Puissance', value: '7 W · IP20' },
    ],
    articleExcerpt:
      'Faille agit comme une tranche d’architecture murale : de jour c’est une composition géométrique, de nuit une fente chaude.',
  },
  {
    id: 'puits',
    name: 'Puits',
    category: 'Spots',
    price: 52000,
    lm: 860,
    k: 2700,
    image: IMG.puits,
    finish: 'Fourreau profond · Collerette laiton',
    palette: ['#C29B52', '#1B231E', '#74967F'],
    summary:
      'Encastré à fleur de plafond, le réflecteur est enfoncé de 40 mm dans son fourreau noir. Résultat : aucun éblouissement même juste dessous.',
    metrics: [
      { label: 'Découpe', value: 'Ø 68 mm' },
      { label: 'Flux lumineux', value: '860 lm' },
      { label: 'Confort', value: 'UGR < 13 · ±25°' },
      { label: 'Puissance', value: '10 W · 2 700 K' },
    ],
    articleExcerpt:
      'Indispensable dans les circulations calmes, Puits isole le point lumineux loin du champ de vision direct.',
  },
  {
    id: 'rail-noir',
    name: 'Rail 48V Brossé',
    category: 'Spots',
    price: 74000,
    lm: 1100,
    k: 3000,
    image: IMG.railNoir,
    finish: 'Rail 48 V · 3 têtes laiton & noir',
    palette: ['#C29B52', '#1B231E', '#536058'],
    summary:
      'Un rail de 2 m basse tension 48 V équipé de trois projecteurs magnétiques orientables qui coulissent sans outil.',
    metrics: [
      { label: 'Longueur', value: '2 000 mm' },
      { label: 'Flux / tête', value: '1 100 lm' },
      { label: 'Tension', value: '48 V continu' },
      { label: 'Faisceau', value: '15° / 24° / 38°' },
    ],
    articleExcerpt:
      'Conçu pour les galeries et ateliers, le rail 48 V permet de repositionner chaque faisceau en quelques secondes.',
  },
  {
    id: 'meridien',
    name: 'Méridien',
    category: 'Suspensions',
    price: 296000,
    lm: 4200,
    k: 3000,
    image: IMG.table,
    finish: 'Barre 240 cm en laiton brossé',
    palette: ['#C29B52', '#74967F', '#EAECE9'],
    summary:
      'Deux mètres quarante de laiton tenus par deux filins acier. Au-dessus d’une table, c’est une ligne continue qui laisse la conversation libre.',
    metrics: [
      { label: 'Longueur', value: '2 400 mm' },
      { label: 'Flux lumineux', value: '4 200 lm' },
      { label: 'Température', value: '3 000 K · IRC 97' },
      { label: 'Puissance', value: '52 W' },
    ],
    articleExcerpt:
      'Sa section fine de 38 × 52 mm délivre un éclairage uniforme sur toute la longueur des tables architecturales.',
  },
  {
    id: 'seuil',
    name: 'Seuil & Duo Sauge',
    category: 'Appareillage',
    price: 54000,
    lm: 0,
    k: 0,
    image: IMG.appareillageSauge,
    finish: 'Laiton affleurant · Volet & 2P+T 16 A',
    palette: ['#74967F', '#C29B52', '#DFC07C'],
    summary:
      'Prise encastrée affleurante 2P+T 16 A en laiton massif brossé, assortie au variateur Tablette sur cloison sauge.',
    metrics: [
      { label: 'Format', value: '86 × 86 mm' },
      { label: 'Intensité', value: '16 A · 230 V' },
      { label: 'Option', value: 'USB-C 65 W' },
      { label: 'Norme', value: 'NF C 15-100' },
    ],
    articleExcerpt:
      'Aucune surépaisseur plastique : la plaque de laiton affleure parfaitement sur l’enduit ou la pierre.',
  },
  {
    id: 'sillage',
    name: 'Colonne Sève 08',
    category: 'Suspensions',
    price: 184000,
    lm: 1600,
    k: 2700,
    image: IMG.heroLuminaire,
    finish: 'Aluminium sauge #74967F · Laiton brossé',
    palette: ['#74967F', '#C29B52', '#EAECE9'],
    summary:
      'L’ensemble architectural signature de la série 08 : suspension cylindrique sauge et colonne verticale à diffuseur opalin chaud.',
    metrics: [
      { label: 'Finition', value: 'Sauge #74967F' },
      { label: 'Flux lumineux', value: '1 600 lm' },
      { label: 'Température', value: '2 700 K · IRC 97' },
      { label: 'Variation', value: 'Phase / DALI' },
    ],
    articleExcerpt:
      'Conçue pour les intérieurs apaisés en pierre pâle, la série Sève associe l’aluminium anodisé sauge au laiton brossé à la main.',
  },
  {
    id: 'galet',
    name: 'Galet & Cheminement',
    category: 'Appliques',
    price: 66000,
    lm: 380,
    k: 2200,
    image: IMG.couloir,
    finish: 'Laiton doux · Éclairage indirect',
    palette: ['#C29B52', '#536058', '#1B231E'],
    summary:
      'Applique murale compacte à halo arrière, idéale pour baliser les couloirs et chevets sans éblouissement nocturne.',
    metrics: [
      { label: 'Diamètre', value: '186 mm' },
      { label: 'Flux lumineux', value: '380 lm' },
      { label: 'Température', value: '2 200 K · IRC 97' },
      { label: 'Puissance', value: '6 W' },
    ],
    articleExcerpt:
      'Le faisceau indirect découpe un halo feutré autour du disque de laiton, créant un repère calme dans la pénombre.',
  },
];

// Compléments exacts du catalogue OBSIDIA pour couvrir toutes les références
export const EXTRA_PRODUCTS: Product[] = [
  {
    id: 'vestige',
    name: 'Vestige',
    category: 'Lampes à poser',
    price: 118000,
    lm: 300,
    k: 2200,
    image: IMG.solstice,
    finish: 'Verre opalin & laiton tourné',
    palette: ['#C29B52', '#EAECE9', '#536058'],
    summary:
      'Une lampe à poser autonome de 18 h sur socle magnétique. Verre soufflé diffusant une lueur douce de fin de journée.',
    metrics: [
      { label: 'Hauteur', value: '326 mm' },
      { label: 'Autonomie', value: '18 h sans fil' },
      { label: 'Température', value: '2 200 K · IRC 98' },
      { label: 'Puissance', value: '5 W' },
    ],
    articleExcerpt:
      'Pensée pour passer du bureau au salon sans câble apparent, elle se recharge par simple pose sur sa base laiton.',
  },
  {
    id: 'equerre',
    name: 'Équerre',
    category: 'Appliques',
    price: 102000,
    lm: 560,
    k: 2700,
    image: IMG.salon,
    finish: 'Bras orientable 180° · Rotule laiton',
    palette: ['#C29B52', '#74967F', '#1B231E'],
    summary:
      'Un angle droit franc à bras orientable sur 180°. La rotule en laiton massif se règle à la main, sans vis apparente.',
    metrics: [
      { label: 'Bras', value: '420 mm' },
      { label: 'Flux lumineux', value: '560 lm' },
      { label: 'Rotation', value: '180° libre' },
      { label: 'Puissance', value: '8 W · 2 700 K' },
    ],
    articleExcerpt:
      'Équerre accompagne les coins lecture grâce à son mécanisme fluide tourné dans notre atelier d’Oran.',
  },
  {
    id: 'cardan',
    name: 'Cardan',
    category: 'Spots',
    price: 58000,
    lm: 720,
    k: 2700,
    image: IMG.detailOr,
    finish: 'Quincaillerie carrée · Orientation 360°',
    palette: ['#C29B52', '#74967F', '#EAECE9'],
    summary:
      'Un cadre carré affleurant et une optique montée sur cardan de précision pour pointer œuvres d’art ou plans de travail.',
    metrics: [
      { label: 'Cadre', value: '92 × 92 mm' },
      { label: 'Flux lumineux', value: '720 lm' },
      { label: 'Orientation', value: '±35° / 360°' },
      { label: 'Confort', value: 'UGR < 16' },
    ],
    articleExcerpt:
      'Son usinage mécanique rigoureux garantit un maintien exact de l’angle d’éclairage sans jamais glisser.',
  },
  {
    id: 'nocturne',
    name: 'Nocturne',
    category: 'Lampes à poser',
    price: 112000,
    lm: 480,
    k: 2200,
    image: IMG.colonneVii,
    finish: 'Contrepoids laiton · Faisceau 28°',
    palette: ['#1B231E', '#C29B52', '#74967F'],
    summary:
      'Une liseuse à contrepoids : le bras tient par le seul équilibre des masses, sans frein ni blocage.',
    metrics: [
      { label: 'Portée', value: '640 mm' },
      { label: 'Flux lumineux', value: '480 lm' },
      { label: 'Température', value: '2 200 K · IRC 98' },
      { label: 'Poids', value: '3,8 kg' },
    ],
    articleExcerpt:
      'D’une simple pression du doigt, le bras s’ajuste au-dessus du livre et demeure immobile grâce au lest interne en laiton.',
  },
];

export const ALL_PRODUCTS: Product[] = [...PRODUCTS, ...EXTRA_PRODUCTS];

export const ARTICLE_CHAPTERS: ArticleChapter[] = [
  {
    index: '01',
    title: 'Calmer l’architecture par le sauge minéral et le laiton doré',
    standfirst:
      'Associer des surfaces mate-sauge (#74967F) à des luminaires et appareillages électriques en laiton massif CuZn37 pour une lumière reposante.',
    paragraphs: [
      'Trop d’installations électriques cherchent l’effet visuel par des contrastes brutaux : noir brillant sur blanc clinique, LED éblouissantes ou plastiques froids. Dans notre atelier d’Oran (Lookmanelec / OBSIDIA), nous adoptons la démarche inverse : laisser l’appareillage se fondre sur la paroi en sauge minérale, et réserver l’éclat doré uniquement aux points de lumière et de contact.',
      'Le laiton brossé à grain fin (CuZn37) répond naturellement aux températures de couleur comprises entre 2 200 K et 2 700 K. La lumière ne frappe pas une surface miroir : elle glisse le long du grain anisotrope pour diffuser une aura ambrée sans reflet dur.',
    ],
    calloutTitle: 'Équilibre lumineux & chromatique',
    calloutMetrics: [
      { label: 'Teinte murale calme', value: '60 % · #EAECE9' },
      { label: 'Anodisation sauge', value: '30 % · #74967F' },
      { label: 'Laiton brossé massif', value: '10 % · #C29B52' },
      { label: 'Rendu des couleurs', value: 'IRC 97 – 98 Ra' },
    ],
    image: ARTICLE_MEDIA.atelier,
    imageCaption:
      'Showroom d’architecture lumineuse : panneaux acoustiques sauge, suspensions en laiton et mobilier en pierre calcaire.',
  },
  {
    index: '02',
    title: 'Mécanique électrique de précision & norme NF C 15-100',
    standfirst:
      'Chaque interrupteur, variateur rotatif et prise affleurante est tourné dans une plaque de 4 mm d’épaisseur et accordé mécaniquement.',
    paragraphs: [
      'Sur un mur architectural, l’appareillage est la première pièce que la main touche en entrant. Nos platines Oracle, variateurs Tablette et prises Seuil remplacent les mécanismes creux par un laiton plein non verni et des chanfreins réguliers de 0,4 mm.',
      'Côté électrique, l’ensemble de la gamme respecte la norme NF C 15-100 et supporte la variation de phase descendante, le 0-10 V ainsi que les bus domotiques DALI et KNX, avec une garantie atelier de 8 ans sur le laiton et 5 ans sur les moteurs LED.',
    ],
    calloutTitle: 'Caractéristiques électriques atelier',
    calloutMetrics: [
      { label: 'Format platines', value: '86 × 86 × 4 mm' },
      { label: 'Protocoles pilotage', value: 'Phase / DALI / KNX' },
      { label: 'Durée de vie LED', value: '50 000 h L80' },
      { label: 'Garantie atelier', value: '8 ans laiton' },
    ],
    image: ARTICLE_MEDIA.appareillage,
    imageCaption:
      'Variateur rotatif Tablette et prise affleurante Seuil en laiton brossé intégrés dans un mur enduit sauge #74967F.',
  },
];

export const MATERIAL_SPECS: MaterialSpec[] = [
  {
    id: 'brass',
    name: 'Laiton Massif CuZn37',
    swatch: '#C29B52',
    origin: 'Fraisage CNC · Brossage main anisotrope',
    description:
      'Alliage plein de 4 à 8 mm d’épaisseur utilisé pour nos platines, colliers et corps de luminaires. Sans vernis synthétique, il patine avec justesse.',
    stats: [
      { label: 'Épaisseur plaque', value: '4,0 mm' },
      { label: 'Brossage', value: 'Grain 320' },
      { label: 'Garantie', value: '8 ans' },
    ],
  },
  {
    id: 'sage',
    name: 'Aluminium Anodisé Sauge',
    swatch: '#74967F',
    origin: 'Bain minéral mat · Teinte #74967F',
    description:
      'Traitement de surface non réfléchissant dissipant efficacement la chaleur des modules LED tout en apaisant l’architecture de la pièce.',
    stats: [
      { label: 'Conductivité', value: '167 W/m·K' },
      { label: 'Brillance', value: '< 10 GU' },
      { label: 'Indice', value: 'IP20 – IP44' },
    ],
  },
  {
    id: 'optic',
    name: 'Opalin Soufflé & Optique UGR',
    swatch: '#EAECE9',
    origin: 'Verre triplex acide · Confort visuel',
    description:
      'Diffuseurs soufflés à la bouche et fourreaux anti-éblouissement garantissant un indice IRC ≥ 97 et une température chaude de 2 200 à 3 000 K.',
    stats: [
      { label: 'Rendu IRC', value: '97 – 98 Ra' },
      { label: 'Éblouissement', value: 'UGR < 13' },
      { label: 'Température', value: '2 700 K' },
    ],
  },
];
