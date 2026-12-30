# État d'avancement

> Les deux devs travaillent à des heures différentes, jamais en simultané — ce fichier EST le relais.
> Règle stricte : `git pull` + lire ce fichier en entier AVANT de coder. Le mettre à jour + `git push` avant de fermer.
> **Signer par NOM** (MEDMEDBEN / Ratybox), plus par rôle : on se signait tous les deux « Dev A ».

### Nouveau domaine : lokmanelec.com (site) et shino.lokmanelec.com (logiciel) — 2026-12-31 (MEDMEDBEN, Claude)
- Décision MEDMEDBEN du 2026-12-31 : le domaine principal devient `lokmanelec.com` (remplace `lookman-elec.com`).
- `infra/proxy` : `lokmanelec.com.conf/.yml` (site, publié dans `/opt/proxy/sites/lokmanelec.com` ; `www.lokmanelec.com`, `lookman-elec.com`, `www.lookman-elec.com`, `lookmanelec.mohamedbennabi.tech` → 301 vers `https://lokmanelec.com`) ; `shino.lokmanelec.com.conf/.yml` (logiciel, `/opt/proxy/sites/shino.lokmanelec.com` ; `elec.mohamedbennabi.tech` ET `shino.lookman-elec.com` gardent l'API pour les logiciels installés, pages → 301). Un routeur Traefik par nom.
- `app/config/prod.json` → `https://shino.lokmanelec.com/api` (prochains builds Windows/APK) ; `siteBaseUrl` (liens à copier) → `https://lokmanelec.com` ; `site/docker-compose.yml` publie dans `/opt/proxy/sites/lokmanelec.com`. Docs (BUILD, DEPLOY, README) mises à jour.
- Sur le VPS : `API_DOMAIN=shino.lokmanelec.com` dans `infra/.env` ; retirer les anciens `lookman-elec.com.*` et `shino.lookman-elec.com.*` de `/opt/proxy` (noms en double sinon).
- Vérifié : `site_links_test.dart` OK. Suites complètes non relancées (seules des adresses ont changé).

### Tableau de bord et Rapports refaits (design system d'analyse) — 2026-12-30 (MEDMEDBEN, Claude)
- Demande MEDMEDBEN du 2026-12-30 : refaire proprement le Dashboard et la page Rapports (onglet « Activité commerciale »), rien d'autre. Onglet « Produits » inchangé.
- Jetons et briques communes : `ui/theme/analytics_tokens.dart`, `ui/widgets/analytics/{analytics_kit,analytics_charts,sortable_table}.dart` (voir `docs/design-system.md` §13). `ExportButton` prend un `label` facultatif (bouton « Exporter » visible).
- Tableau de bord (`home_screen.dart`, `dashboard_sections.dart`, `sales_simulation.dart`) : ADMIN = barre collante (Aujourd'hui / 7 j / 30 j / Ce mois / 12 mois / dates précises + « Comparer »), 6 KPI de la période (CA, marge + taux, ventes, panier, retours — baisse verte —, créances) lus sur `/reports/sales` période + précédente ; courbe du CA vs période précédente en pointillés ; « À faire maintenant » ; catégories (barre 100 %) ; meilleurs produits ; état du stock (anneau) ; simulation (prix, volume, remise → CA, marge, panier, courbe simulée vs réelle, « Revenir au réel ») ; jours forts (CA moyen par jour de la semaine, 12 semaines) ; « En ce moment » (CA du jour, caisse, valeur du stock, dettes fournisseurs, tâches) ; tableau à réapprovisionner. VENDEUR / MAGASINIER : résumé du jour seulement (comme le serveur le donne), sans période. `dashboard_charts.dart` supprimé.
- Calculs purs : `home/application/dashboard_analysis.dart` (jours d'une période, séries complétées à 0, moyennes par jour de semaine, simulation en ENTIERS, `scalePct` arrondi).
- Rapports (`business_reports_screen.dart`) : barre collante + export (Ventes, Stock, Achats), 6 KPI comparés, évolution CA / nombre de ventes, répartition par catégorie, tableaux triables (par jour, par catégorie, remises et prix baissés, emplacements, fournisseurs avec pastille de réception), détail des ventes, stock et achats en KPI. `previousSalesReportProvider` + `reportCompareProvider`.
- Serveur inchangé (aucune migration). Chiffres = ceux du serveur : chaque vente, retour, échange compté à son jour ; période et CA réservés à l'admin.
- Vérifié : RIEN compilé ni testé (choix de MEDMEDBEN : pas d'installation, pas de captures). Tests adaptés à l'aveugle : `home_screen_test.dart`, `business_reports_screen_test.dart`. À lancer : `dart run build_runner build`, `flutter analyze`, `flutter test`.

### Caisse et stock : trois vues (ligne, carré, grille) avec photos — 2026-12-30 (MEDMEDBEN, Claude)
- Demande MEDMEDBEN du 2026-12-30 : dans la vente puis le stock, choisir entre ligne, carré et grille, et voir la photo de chaque produit sans cliquer.
- Partagé : `catalog/presentation/product_views.dart` : `ProductView` (list / square / grid), `productViewProvider` (choix gardé sur le poste, clé locale `product_view.vente` / `product_view.stock`), `ProductViewToggle`, `productGridDelegate`, `ProductPhotoCard` (carte à grande photo). `ProductThumbnail.fill` : la vignette remplit sa place (icône neutre si pas de photo).
- Caisse (poste) : sélecteur à droite des catégories ; ligne = liste de la recherche (photo 48) ; carré (défaut) = tuiles compactes avec photo 56 à gauche ; grille = grande photo, prix, stock, ⓘ en haut à gauche, quantité au panier en haut à droite. Téléphone : inchangé (pas de catalogue, seulement la recherche, déjà avec photos).
- Stock : sélecteur à droite de la recherche (poste) ou dessous (téléphone) ; ligne (défaut) = tableau avec photo 32 (poste) / cartes actuelles (téléphone) ; carré = tuile photo + quantité colorée ; grille = grande photo, état, quantité. Un appui ouvre la fiche de stock, comme avant.
- Vérifié : rien compilé ni testé (SDK Flutter absent, pas d'installation). À lancer : `flutter analyze`, `flutter test`.

### Panneau unique de retour et d'échange ; bon d'échange — 2026-12-30 (MEDMEDBEN, Claude)
- Demande MEDMEDBEN du 2026-12-30 : un seul grand panneau, simple à remplir, pour le retour ET l'échange, qu'on parte d'un bon ou d'un article seul.
- App : `return_panel.dart` (`showReturnPanel` / `openReturnPanel`) remplace `sale_return_dialog.dart` et `free_return_dialog.dart` (supprimés) et la recherche de bon de `returns_history.dart`. Étapes : 1 bon d'origine (cherché par n° ou client, facultatif), 2 client (celui du bon, sinon liste ou saisie), 3 articles rendus (lignes du bon avec le rendable, ou articles du catalogue avec prix), 4 articles pris (échange), 5 remboursement / règlement (espèces, ou dette si le bon a un reste dû), motif ; pied fixe avec rendu, pris, différence. Bascule Retour / Échange en tête. Historique : boutons « Nouveau retour » (rouge) et « Nouvel échange » (violet) ; détail d'un bon : « Retour d'articles » et « Échange ».
- Serveur : `POST /sales/exchanges` (`SaleReturnsService.exchange`), UNE transaction : vente des articles pris (`SalesService.createInTx`, payée comptant, ou à payer si DETTE) puis retour (sur le bon ou libre), reliés par `SaleReturn.exchangeSaleId` (migration `20261230200000_sale_exchange`). Idempotent par la clé du retour. Le retour libre passe par `createFreeInTx` (même code que la route). Les deux comptent le jour de l'échange : le CA bouge de la différence.
- Historique : l'échange est UNE ligne violette (rendus, pris, différence, nouveau bon) ; la vente née d'un échange (`SaleDto.exchangeReturnId`) n'est pas listée à part. Annuler le retour d'un échange laisse la vente (dit dans la confirmation).
- Bon d'échange (PDF du retour) : date de l'échange, bon d'origine, nouveau bon, établi par, articles rendus en négatif puis articles pris, total « DIFFÉRENCE À PAYER » / « DIFFÉRENCE RENDUE » (en lettres sans signe), motif s'il existe.
- Vérifié : rien compilé ni testé (pas d'installation, choix de MEDMEDBEN). Nouveau test e2e « échange sur un bon et sans bon ». À lancer : `npx prisma generate`, `tsc`, `npm test`, e2e `sale-edit`, `build_runner`, `flutter analyze`.

### Chaque action à son propre jour : retours, modifications, couleurs, bon de retour — 2026-12-30 (MEDMEDBEN, Claude)
- Décision MEDMEDBEN du 2026-12-30 : chaque vente, retour ou modification de bon est une action À PART, comptée dans le CA du jour où elle a lieu ; si elle se rattache à une vente, elle garde seulement un renvoi vers le bon d'origine, sans changer le jour ni le montant de la vente.
- Modifications : nouvelles tables `SaleEdit` / `SaleEditLine` (migration `20261230090000_sale_edit_own_day`) : écarts signés (HT, TVA, TTC, espèces, quantité et montant par produit), écrits par `SalesService.edit` dans la même transaction. Rapport des ventes, historique (résumé) et tableau de bord : une modification est retirée du jour de la vente et ajoutée à son propre jour (`BusinessReportService.editsWhere` / `editsByDay`, 4e paramètre de `salesTotals`). `GET /sales/edits` (même filtre que les retours) : AJOUT, ECHANGE, RETRAIT ou PRIX. `SaleDto.originalTotalTtc` (montant du jour de la vente) et `editCount`. Les modifications faites AVANT cette version n'ont pas d'écart enregistré : elles restent comptées au jour de leur vente.
- Retour sans bon : compté au jour du retour (plus au jour d'achat déclaré). `SaleReturn.purchasedAt` garde la date déclarée pour information ; la migration bascule les anciens retours sans bon au jour où ils ont été faits. La fenêtre « Retour sans bon » ne demande plus la date d'achat (`purchasedAt` facultatif côté serveur).
- Bon de retour : date du retour, renvoi « Bon d'origine », « Établi par », prix unitaire = montant rendu / quantité (remise comprise), total « TOTAL DU RETOUR », motif seulement s'il existe ; plus de date d'achat.
- App, historique des ventes : une couleur par action (`history_colors.dart`) : vente vert, ajout bleu, échange violet, retrait orange, retour rouge, annulé gris. La vente garde son montant du jour et ne devient plus rouge quand un retour est fait ensuite (simple mention). Modifications en lignes à part (`edits_history.dart`, `EditTile`), un appui ouvre le bon d'origine.
- Vérifié : rien compilé ni testé dans la session (dépendances backend non installées, SDK Flutter absent) : à faire avant fusion (`npx prisma generate`, `tsc`, `npm test`, e2e `sale-edit`, `dart run build_runner build`, `flutter analyze`). Nouveau test e2e : « modification = action à part ».
- Non changé : une ANNULATION de vente (admin) retire toujours la vente de son propre jour.

### Photos du site plus nettes — 2026-12-29 (MEDMEDBEN, Claude)
- Plainte client : photos des articles peu lisibles. Causes (`app/lib/core/photos.dart`) : `copyResize` du paquet `image` en « au plus proche » par défaut (pixels sautés, texte crénelé) ; photo du site toujours recompressée (JPEG 85, ≤ 1 600 px ; double compression sur téléphone).
- Correctif : réduction lissée (`Interpolation.cubic`) partout (photo produit, document, site). Photo du site : envoyée **intacte** si JPEG/PNG/WebP droite, ≤ 2 400 px et < 1,9 Mo ; sinon ≤ 2 400 px qualité 92 (puis paliers jusqu'à passer sous 2 Mo). Téléphone : sélecteur à 2 400 px qualité 100.
- Les photos déjà envoyées restent comme elles sont : les renvoyer depuis le fichier d'origine pour les articles concernés.
- Vérifié : flutter analyze 0, flutter test 603 OK (dont `site_photo_test.dart`).

### Liens du site à copier (pubs) ; recherche téléphone qui monte — 2026-12-28 (MEDMEDBEN, Claude)
- Logiciel › Boutique en ligne › onglet **Liens** (`site_links_tab.dart`, tous ceux qui voient l'espace site) : Articles (fiches publiées, photo) / Catégories (nb d'articles) / Pages (Accueil, Boutique, En place) ; recherche souple ; bouton « Copier » ; suivi de pub facultatif (`?utm_source=facebook|instagram|google|tiktok|whatsapp&utm_medium=pub&utm_campaign=lookman`).
- Site : nouvelle adresse `/boutique/<catégorie>` (boutique filtrée) ; `categorySlug` (`storefront.tsx`) = `siteCategorySlug` (Dart) : sans accents, minuscules, tirets (test `site_links_test.dart`).
- Caisse téléphone : toucher la barre de recherche la fait monter en haut (onglets, caisse et panier retirés, bouton « Annuler ») ; après un choix ou un scan, retour au panier. Coque mobile : barre du bas et encoche masquées pendant toute saisie.
- Vérifié : flutter analyze 0, flutter test 600 OK (+ test des liens) ; site `tsc` 0 + build OK.

### Domaines officiels : lookman-elec.com (site) et shino.lookman-elec.com (logiciel) — 2026-12-28 (MEDMEDBEN, Claude)
- Nginx / Traefik (`infra/proxy`) : `lookman-elec.com.conf/.yml` (site ; www et lookmanelec.mohamedbennabi.tech → 301 vers lookman-elec.com) ; `shino.lookman-elec.com.conf/.yml` (logiciel ; l'ancien `elec.mohamedbennabi.tech` garde l'API — logiciels Windows/Android déjà installés — et redirige les pages). Un routeur Traefik par nom (un certificat chacun).
- Site publié dans `/opt/proxy/sites/lookman-elec.com` ; logiciel web dans `/opt/proxy/sites/shino.lookman-elec.com` (via `API_DOMAIN=shino.lookman-elec.com` dans `infra/.env` du VPS). `app/config/prod.json` → `https://shino.lookman-elec.com/api` (prochains builds Windows/APK). Lien « voir sur le site » du logiciel → `https://lookman-elec.com`.
- Sur le VPS : retirer les anciens fichiers `elec.mohamedbennabi.tech.*` et `lookmanelec.mohamedbennabi.tech.*` de `/opt/proxy` (sinon noms en double).

### Recherche souple partout ; caisse : résultats avec photos, téléphone rangé — 2026-12-28 (MEDMEDBEN, Claude)
- Serveur `common/search.ts` (+ `search.spec.ts`) : même recherche que `app/lib/core/search.dart` (sans accents, mots dans le désordre, une faute tolérée, classement). **Clients** et **fournisseurs** (`findAll` avec `q`) : fiches classées en mémoire avec elle (nom, code, téléphone) ; le tri demandé ne s'applique pas pendant une recherche (classement par pertinence). **Ventes, devis, retours, utilisateurs** : `wordsWhere` — chaque mot tapé, dans n'importe quel ordre, cherché tel quel et sans accent (plus le téléphone du client). Stock / catalogue : déjà locaux et souples.
- Caisse (`sales_screen.dart`) : la recherche affiche une liste `_SearchResults` (photo `ProductThumbnail`, nom, stock coloré, référence, prix, « × n » si déjà au panier, ⓘ, +) — sur ordinateur à la place de la grille pendant la frappe ; sur téléphone juste sous la barre (plus de liste flottante de l'`Autocomplete`, cachée par le clavier, ni de nom resté dans la barre après le choix). Bouton ✕ pour effacer. Téléphone : panier masqué pendant une recherche, zone de paiement masquée quand le clavier est ouvert, total + bouton sur une seule rangée.
- Vérifié : backend jest 205/207 (les 2 échecs = `import.spec.ts` « fichier illisible », lent en suite complète, passe seul, non touché), `tsc` 0 ; flutter analyze 0, flutter test 600 OK. E2E non lancés (base Docker arrêtée). `npx prisma generate` nécessaire en local après le pull (champ client des retours).

### Site : couleurs du logiciel posées plus sûrement — 2026-12-27 (MEDMEDBEN, Claude)
- Med : couleurs toujours absentes du site alors que `GET /api/storefront/settings` les renvoie (VPS sur 3b2ab8d). Code du site relu (lecture, `applyAppearance`, variables CSS, bundle compilé) : correct. Cause la plus probable : fichiers du site pas republiés ou ancienne page gardée par le navigateur.
- `storefront.tsx` : réglages lus en `no-store` ; couleurs posées dès l'arrivée des réglages (plus d'attente du catalogue, ni d'échec si le catalogue échoue) ; dernières couleurs gardées (localStorage `lookman:apparence`) et posées avant le premier affichage.
- Vérifié : `tsc` 0, `npm run build` OK. Poussé sur develop.

### Site + logiciel : photo d'accueil importable + couleurs qui « n'arrivent pas » — 2026-12-26 (MEDMEDBEN, Claude)
- Enquête « couleurs changées dans le logiciel, site inchangé » : la chaîne est bonne dans le code (DTO, service, route publique, `applyAppearance`, classes CSS compilées). Cause probable = déploiement : serveur pas reconstruit/migré (le PUT échoue alors), fichiers du site pas reconstruits, ou ancienne page d'entrée gardée par le navigateur (Nginx ne mettait aucun Cache-Control sur index.html).
- Nginx (`infra/proxy/nginx/conf.d/lookmanelec.mohamedbennabi.tech.conf`) : `location = /index.html` avec `Cache-Control: no-cache` (+ en-têtes de sécurité). À recopier dans `/opt/proxy/nginx/conf.d/` puis `nginx -s reload`.
- Fond de la photo d'accueil (`.hero-stage`), grand mot LOKMAN et son dégradé suivent maintenant la palette (étaient en dur).
- Photo d'accueil : `hero.imageId` (UUID d'une image de la médiathèque du site) dans `appearance` ; public → `hero.image` = `/api/storefront/media/<id>` seulement si l'image existe encore (`appearanceWithImage`), l'identifiant brut ne sort pas. Site : `HeroUnmask` l'affiche à la place de la photo d'origine (bulles des luminaires masquées, elles visent la photo d'origine). Logiciel : carte « Apparence du site » → « Importer une photo » (envoi dans la médiathèque) / « Photo d'origine ».
- Vérifié : backend jest 204/204 (2 tests de plus dans `site-appearance.spec.ts`), `tsc` 0 ; site `tsc` 0 + build OK. Flutter non compilé, Nginx non testé ici.

### Retours : client d'un retour sans bon — 2026-12-26 (MEDMEDBEN, Claude)
- Décision MEDMEDBEN du 2026-12-26 : un retour fait à partir d'un produit (retour libre, sans bon) peut nommer le client, choisi dans la liste ou saisi (nom, téléphone), pour que le bon de retour le mentionne. Ni dette ni compte client ne bougent ; un retour sur un bon garde le client du bon.
- Serveur : `SaleReturn.customerId` (lien `Customer`), `customerName`, `customerPhone` (migration `20261226180000_sale_return_customer`). `POST /sales/returns` accepte `customerId` OU `customerName`/`customerPhone` ; client de la liste : nom et téléphone figés sur le retour. Historique : nom du client affiché et cherchable ; PDF « BON DE RETOUR » : bloc client (adresse de la fiche si client de la liste).
- App : fenêtre « Retour sans bon » (`free_return_dialog.dart`) : section « Client (facultatif) » avec « Choisir dans mes clients » (`pickCustomer` dans `buyer_picker.dart`, même liste que la caisse) ou saisie nom + téléphone.
- Vérifié : rien compilé ni testé dans la session (dépendances backend non installées, SDK Flutter absent) : à faire avant fusion (`npx prisma generate`, `tsc`, `npm test`, `flutter analyze`). Migration à jouer au déploiement.

### Site + logiciel : apparence réglable (palette et textes de la photo d'accueil) — 2026-12-26 (MEDMEDBEN, Claude)
- Serveur : `SiteSettings.appearance` (Json, migration `20261226150000_site_appearance`) ; `SiteAppearanceDto` = `colors` (8 couleurs facultatives, **#RRGGBB seulement**, clés inconnues refusées) + `hero` (titre ≤120, sous-titre ≤300, 2 boutons ≤40, 6 petites lignes ≤40). PUT `/site/admin/settings` (admin) ; `null` = retour à l'origine. Public : `GET /storefront/settings` → `appearance` filtré (`SiteShopService.publicAppearance`). Test : `site-appearance.spec.ts` (4).
- Site : les couleurs passent par des variables CSS (`--bg`, `--surface`, `--sage-deep`, `--coral`, `--gold`, `--ink`, `--mid`, `--panel`, nuances déduites par `color-mix`) ; ~350 couleurs en dur des composants remplacées par ces variables ; `applyAppearance` les pose au chargement. Photo d'accueil : titre, sous-titre, boutons, petites lignes lus de `appearance.hero` (sinon textes d'origine).
- Logiciel : Site › Réglages › carte « Apparence du site » (`site_appearance_card.dart`) : aperçu en direct, 8 couleurs (pastilles + code libre, retour à l'origine), textes de la photo d'accueil, bouton « Enregistrer l'apparence ».
- Vérifié : backend jest 202/202, `tsc` backend 0 ; site `tsc` 0 + `npm run build` OK. **App Flutter non compilée** (SDK absent de la session cloud) : à vérifier par `flutter analyze` / build. Migration non jouée en local.

### Site : téléphone un peu plus dense — 2026-12-26 (MEDMEDBEN, Claude)
- Classe `.m-compact` (`index.css`) : `zoom: 0.93` sous 640 px, posée sur les blocs de contenu (boutique, tendances, bande de services, zones de l'accueil, « En place », fiche produit, suggestions, pied de page). Photo d'accueil, barre du haut, barre d'achat fixe, aperçu rapide et zoom photo non réduits (éléments fixes). Ordinateur inchangé. L'aperçu rapide est sorti de la `<section>` boutique pour rester hors du zoom.
- Vérifié : `tsc` 0, `npm run build` OK. Poussé sur develop.

### Site : favoris, aperçu rapide, coche verte après commande — 2026-12-26 (MEDMEDBEN, Claude)
- Favoris (`data/favorites.ts`, `FavButton.tsx`) : cœur sur les cartes (boutique, accueil) et sur la photo de la fiche ; gardés dans le navigateur (localStorage), sans compte. Boutique : pastille « N favoris » en bascule + case « Mes favoris » dans Filtres.
- Aperçu rapide (`QuickView.tsx`) : bouton œil sur les cartes de la boutique → mini panneau par-dessus la page (photos à faire défiler, catégorie, nom, prix, résumé, couleurs, Acheter, Voir la fiche), Échap ou clic dehors pour fermer.
- Commande réussie (`OrderForm.tsx`) : coche verte animée (rond, tracé de la coche, halo) < 1 s.
- Vérifié : `tsc` 0, `npm run build` OK. Poussé sur develop.

### Site : « En promo » et rayons en bascule — 2026-12-26 (MEDMEDBEN, Claude)
- `ShopSection.tsx` : la pastille « N en promo » de l'en-tête active ET désactive le filtre promo (pleine + croix quand active), synchronisée avec la case du panneau Filtres ; un 2e clic sur le rayon actif revient à « Tout ».
- Vérifié : `tsc` 0, `npm run build` OK. Poussé sur develop.

### Site : nouvelle typographie (serif pour les titres) — 2026-12-26 (MEDMEDBEN, Claude)
- Sur le modèle envoyé par MEDMEDBEN : titres (h1–h4) et noms d'articles en **Gelasio** (serif proche de Georgia, graisse 500, classe `.font-heading`) ; textes, boutons, prix et libellés en **Assistant** (`--font-display` et `--font-body`). Space Grotesk et Plus Jakarta Sans retirés du chargement Google Fonts (`index.html`).
- Vérifié : `tsc` 0, `npm run build` OK. Poussé directement sur develop (règle « push direct » de MEDMEDBEN du 2026-12-26).

### Site : fiche produit rangée (caractéristiques avant l'achat, espacements) — 2026-12-26 (MEDMEDBEN, Claude)
- `ProductDetailPage.tsx` : ordre du bloc d'achat = catégorie, nom, prix, résumé, **Caractéristiques** (6 lignes + « Voir les N caractéristiques »), couleurs, Acheter + formulaire, WhatsApp/Partager, engagements sous un filet. Les tuiles « points clés » et la carte « Fiche technique » du bas sont remplacées par ce bloc.
- Bas de page : description seule, pleine largeur (titre à gauche, texte à 68 caractères par ligne max) ; grand espace puis filet avant « Complétez votre installation ».
- Espacements harmonisés (fil d'Ariane, colonnes, sections). Vérifié : `tsc` 0, `npm run build` OK. Pas de capture.

### Site : cartes refaites, filtres et vues de la boutique, vert sombre unique — 2026-12-26 (MEDMEDBEN, Claude)
- Cartes produit (`ShopSection.tsx`, `PageSections.tsx`) : prix toujours sur une ligne (`whitespace-nowrap`) ; sur téléphone en grille, bouton Acheter sous le prix, pleine largeur.
- Boutique : 3 filtres (catégorie = rayons, « En promo seulement », prix min/max en DA) — colonne sur ordinateur, bouton « Filtres » sur téléphone ; 3 vues (grille, colonnes = grandes cartes, ligne = liste). « En promo » n'est plus un rayon mais un filtre.
- Fiche produit : bande sombre « Commande simple » sous la présentation retirée (jugée en trop).
- Palette (décision MEDMEDBEN du 2026-12-26) : le vert sauge est remplacé partout par le vert sombre des nouveaux boutons (`--sage-deep` #1E3328, `--sage` #3F5A4A) → 3 couleurs : vert sombre, or, corail.
- Vérifié : `tsc` 0, `npm run build` OK. Pas de capture. Rien côté serveur.

### Site : couleur corail, boutique en rayons, achat direct sans panier, fiche = landing page — 2026-12-26 (MEDMEDBEN, Claude)
- Design system (`index.css`) : UNE couleur en plus, corail (`--coral` #E2603F, `--coral-deep`, `--coral-tint`), gardée pour ce qui doit attirer l'œil : bouton Acheter (`.btn-coral`), promos (`.tag-coral`), repères de section (`.eyebrow`, point corail), champs actifs (`.field`).
- **Plus de panier** (décision MEDMEDBEN du 2026-12-26) : `CartDrawer.tsx` supprimé, bouton Panier retiré du haut (remplacé par « Acheter en ligne » → boutique). Partout, « Acheter » ouvre la fiche avec le formulaire déplié (`App.tsx` `openProduct(p, true)`).
- Fiche produit = landing page (`ProductDetailPage.tsx`) : galerie + bloc d'achat compact (points clés en tuiles, prix, « Acheter maintenant » qui déplie `OrderForm.tsx` : couleur, quantité, nom/téléphone/wilaya/adresse, Confirmer → `POST /storefront/orders`, inchangé côté serveur) ; présentation + fiche technique dans une carte ; bande « Commande simple » en 3 étapes avec rappel d'achat ; suggestions « Complétez votre installation » avec titre à filet corail ; barre d'achat fixe sur téléphone.
- Boutique (`ShopSection.tsx`) : colonne « Rayons » avec nombres sur ordinateur (pilules sur téléphone), filtre « En promo », compteurs en tête, cartes avec catégorie, promo corail et bouton Acheter. Accueil : bande de services sous la hero (`ServiceStrip.tsx`), titre des Tendances. Pied de page en colonnes (`SiteFooter.tsx`, coordonnées des Réglages).
- Vérifié : `tsc` 0 erreur, `npm run build` OK. Pas de capture (pas de navigateur dans la session cloud) : à valider sur le web. Rien côté serveur. Déploiement : site seul.

### Site : photo hero nette ; guide d'achat ; envol vers le panier — 2026-12-24 (MEDMEDBEN, Claude)
- `hero_salon_lokman.jpg` refaite depuis l'originale (Downloads, 708 Ko) : 2752×1536 (×2 Lanczos + netteté légère), 789 Ko — l'ancienne était trop compressée (177 Ko).
- Ajout au panier (`App.tsx` `flyToCart`) : la photo de l'article vole du point touché au bouton Panier, qui rebondit ; bulle « Terminez votre achat ! » 6 s sous le bouton (ouvre le panier). Le panier ne s'ouvre plus tout seul.
- Panier (`CartDrawer.tsx`) : étapes 1 Panier & infos → 2 Vérification → 3 Appel ; mini-notice sous le formulaire ; « Passer à l'achat » ouvre une fiche récap (articles, total, livraison, notice d'appel) avec « Confirmer la commande » (seul ce bouton envoie la commande) et « Modifier ».
- Vérifié : `tsc` 0, `npm run build` OK. Rien côté serveur.

### Site : logo LOKMAN en haut à gauche ; voile de la hero adouci — 2026-12-24 (MEDMEDBEN, Claude)
- `TopBar.tsx` : le bouton blanc « LOOKMAN ELEC » est remplacé par le médaillon or `assets/images/logo_lokman_badge.jpg` (288 px, 22 Ko), 56 px mobile / 72 px desktop, liseré or + halo ; aussi dans le menu mobile.
- `HeroUnmask.tsx` : dégradé blanc du bas plus doux (26 % de haut, 0.82 → 0) + léger halo blanc derrière le texte pour rester lisible.
- Vérifié : `tsc` 0 erreur, `npm run build` OK. Déploiement : site seul.
- Hero téléphone = même scène que sur PC : photo sur toute la hauteur avec les étiquettes à loupe, qui glisse seule de gauche à droite (arrêt au toucher, défilement au doigt, reprise après 4 s sans geste) ; texte + boutons en bas sur la photo. L'ancien bloc à part (photo 16:9 + puces numérotées) est retiré.

### Boîte à outils « comme Shopify » ; nouvelle hero à luminaires repérés — 2026-12-24 (MEDMEDBEN, Claude)
- Logiciel, Site › Mise en page : « Ajouter une zone » ouvre une boîte à outils en grille (groupes Mise en avant / Produits / Contenu / Images), chaque composant avec son schéma et son icône ; au survol, grand aperçu à droite + « Ajouter cette zone » (`site_zone_visuals.dart` : `ZoneMockup`). L'éditeur d'une zone montre en tête son APERÇU RÉEL (fenêtre de navigateur, contenu, images, couleurs, cadre), mis à jour en direct (`ZonePreview`).
- Style du panneau par zone : cadre (aucun, trait fin, épais, double, tirets), couleur du cadre, couleur du panneau (palette de 12 + couleur libre #RRGGBB), coins, espacement, ombre. Serveur : `frame`, `frameColor`/`panelColor` (`#RRGGBB` uniquement), `corners`, `spacing`, `shadow` dans `SiteSectionDto`, sortis par `publicSections` ; site : `wrap()` de `PageSections.tsx` (texte clair sur panneau foncé). Bandeau promo et logos (bandes pleine largeur) n'en ont pas.
- Hero (`site/src/components/HeroUnmask.tsx`, code fourni par MEDMEDBEN) : photo du salon (`hero_salon_lokman.jpg`, 177 Ko), 6 luminaires repérés (`KIT_PIECES` dans `data/catalog.ts`). Ordinateur : étiquettes à loupe reliées aux luminaires, profondeur à la souris, fiche au clic. Téléphone : photo entière 16:9 avec repères numérotés et étiquettes numérotées dessous (les repères mobiles du code fourni visaient une photo portrait non fournie ; la même photo sert aux deux). Bouton « À propos » → « En place ».
- Preuves : backend jest 198/198, e2e `site-orders` 5/5 (styles + couleurs malveillantes refusées), flutter test 600 OK, `flutter analyze` site OK, site `tsc` + `npm run build` OK.

### Site : fiche produit « grand magasin » — 2026-12-24 (MEDMEDBEN, Claude)
- `site/src/components/ProductDetailPage.tsx` refait : boutons Accueil / Boutique en haut et en bas, fil d'Ariane (catégorie cliquable = boutique filtrée) ; galerie avec vignettes, flèches, compteur et zoom plein écran (Échap, flèches) ; bloc d'achat (prix, économie, couleurs, quantité, Ajouter au panier, Commander sur WhatsApp si réglé, Partager/copier le lien) ; engagements (paiement à la livraison, livraison, conseil, horaires) ; fiche technique en tableau (catégorie, couleurs, caractéristiques) + description + carte « Besoin d'aide ? » ; suggestions « Vous aimerez aussi » en carrousel qui défile seul (pause au survol/toucher, flèches ; associés puis même catégorie puis le reste, 12 max) ; barre d'achat fixe sur téléphone.
- Preuve : site `tsc` + `npm run build` OK. Aucune route serveur touchée.

### Site : hero = photo seule ; cartes catégories ; séparations dorées — 2026-12-24 (MEDMEDBEN, Claude)
- Hero (`site/src/components/HeroUnmask.tsx`) : la photo du salon seule, entière (luminaires WebGL, variateur, carte d'info, logo, chevrons retirés ; `utils/contours.ts`, `HERO_MEDIA`, `KIT_PIECES` supprimés). Dans le logiciel la zone s'appelle « Photo d'accueil ».
- Nouvelle zone « Cartes catégories » (`categoryCards`) : par carte, une image de la médiathèque (`items[].mediaId`) et un nom ; clic = boutique filtrée sur ce nom. Serveur : `SiteSectionItemDto.mediaId` (UUID), `publicSections` sort `items[].image` (média existant seulement). Logiciel : éditeur avec raccourcis vers les catégories des fiches publiées ; modèle « Classique » la place avant la boutique.
- Séparations dorées : `.home-flow > * + *::before` (filet or + losange) entre deux zones de l'accueil.
- Preuves : backend jest 198/198, e2e `site-orders` 5/5 (cartes catégories couvertes), flutter test 600 OK, `flutter analyze` site OK, site `tsc` + `npm run build` OK.

### Site : photo du salon en fond de hero ; photos produits telles qu'envoyées — 2026-12-24 (MEDMEDBEN, Claude)
- Hero : `site/src/assets/images/hero_salon_lokman.jpg` (photo fournie, barre de textes du bas coupée) en fond de `.hero-stage` (`site/src/index.css`).
- Photos produits : plus de boîte 4:3 sur fond blanc ni de marge ; `.product-photo` = largeur 100 %, hauteur naturelle (boutique, fiche, tendances, zones). `.product-photo-fit` (contain, sans marge) reste pour les boîtes fixes (vignettes de la fiche, diaporama du concept).
- Catalogue vide dans le logiciel (776 au tableau de bord, rien ailleurs) : serveur sain (804 produits, migrations à jour, aucune erreur) ; c'était le navigateur, réglé côté MEDMEDBEN.
- Preuve : `npm run build` (site) OK. Déploiement : `cd /gestion-magasin && git pull origin develop && cd site && docker compose up -d --build --remove-orphans`.

### Recherche souple, promo en nouveau prix, ordre aléatoire, nouvelles zones — 2026-12-26 (MEDMEDBEN, Claude)
- **Recherche d'articles souple** partout (caisse, catalogue, stock, pertes, inventaire, achats, retours, site,
  sélecteurs) : `app/lib/core/search.dart` (`searchFilter` / `matchesSearch`) — une lettre suffit, mots dans le
  désordre, sans accents ni ponctuation, une faute tolérée dès 4 lettres, classement par pertinence. Le catalogue
  local filtre en Dart (`CatalogRepository.watchProducts`). Serveur : `ProductsService` cherche mot par mot.
  Tests `test/core/search_test.dart`.
- **Promo en nouveau prix** : `SitePublication.promoFixedPrice` (centimes), prioritaire sur le % (`saleOf`, même
  calcul vitrine ET commandes) ; fiche : « En % » / « Nouveau prix » (ancien prix barré).
- **Vitrine** : ordre « Mon ordre » / « Aléatoire à chaque visite » / « Plus récentes » (`SiteSettings.shopOrder`,
  mélange serveur), « Mélanger une fois », boutique **groupée par catégorie** (`shopGrouped`).
- **Nouvelles zones** : bandeau promo défilant, carrousel de marques (logos), diaporama auto, catégories (vignettes
  → boutique filtrée), compte à rebours, avis clients ; médias jusqu'à 24 par zone.
- Migration `20261226090000_site_promo_order` (ajouts seulement).
- Audit `security-reviewer` : rien de critique/important ; corrigés : nouveau prix ≥ 10 % du prix (même plafond que
  le %), anciens prix gardés dans l'audit. Recherche serveur encore sensible aux accents (l'app, elle, les ignore).
- Preuves : unit 198/198 ; `tsc` + eslint OK ; `vite build` OK ; `flutter analyze` 0 ; flutter test 600 OK (92
  ignorés) après mise à jour du test catalogue (« % » ne filtre plus rien : ponctuation ignorée).
- **Prochaine étape** : e2e `site-orders` quand Docker répond ; déployer logiciel + site.

### Site : photos au bon format, prix du site, mise en page en zones — 2026-12-24 (MEDMEDBEN, Claude)
- **Photos** : le site les affiche ENTIÈRES (`.product-photo` = `object-fit: contain`, fond blanc, plus de zoom au
  survol) au lieu de les rogner en 4/3. Logiciel : `pickSitePhotoProvider` / `compressSitePhoto` (`core/photos.dart`)
  redresse l'orientation (EXIF), garde la transparence (PNG), ≤ 1 600 px, < 2 Mo ; aperçus `SitePhoto` en contain.
- **Prix du site** : `SitePublication.sitePrice` (centimes, null = tarif par défaut), champ « Prix sur le site » de la
  fiche. Vitrine ET commandes (`placeOrder`) prennent `sitePrice ?? tarif` ; promo calculée dessus. ≤ 1 M DA ; total
  de commande > Int refusé (422).
- **Mise en page** (onglet admin « Mise en page », `site_layout_tab.dart`) : `SiteSettings.sections` (Json, null =
  accueil d'origine), validé par `SiteSectionDto` ; zones hero / trending / shop / concept (blocs d'origine) +
  bannière, image et texte, sélection de produits, galerie, texte, points forts, contact ; ajout, glisser, masquer,
  dupliquer, modèles (Classique, Vitrine promo, Magazine, Page vide). Public : `GET /storefront/settings` rend
  `sections` résolues (`publicSections` : masquées retirées, fiches publiées → slugs, médias → URL). Site :
  `PageSections.tsx` + `App.tsx`.
- **Médiathèque** `SiteMedia` : `GET/POST/DELETE /site/admin/media` (ADMIN, `site.manage`), public
  `GET /storefront/media/:id`. Migration `20261224090000_site_builder` (ajouts seulement).
- Audit `security-reviewer` : rien de critique/important ; 3 mineurs corrigés (plafond prix, total Int, suppression
  média tolérante, ids de zone uniques). Le vendeur (`site.publish`) peut poser le prix du site (tracé).
- Preuves : unit 197/197 ; `tsc` + eslint OK ; `vite build` OK ; `flutter analyze` 0 problème ; flutter test 597 OK (92 ignorés).
  e2e écrits (`site-orders.e2e-spec.ts` : prix du site, mise en page + médiathèque + droits) mais NON
  lancés : Docker Desktop ne répondait plus sur le poste.
- **Prochaine étape** : lancer `npm run test:e2e -- site-orders` dès que Docker répond ; déployer logiciel + site.

### Main libre sur ventes et retours — 2026-12-19 (MEDMEDBEN, Claude)
- Demande MEDMEDBEN : modifier librement ventes et retours déjà enregistrés, pour qui vend (admin et vendeur).
- **Annuler un retour** : `POST /sales/returns/:id/cancel` → `SaleReturnsService.cancel` : une transaction, articles
  ressortis (mouvement RETOUR_CLIENT négatif, jamais bloqué par le stock ni une désactivation —
  `stock-ledger.service.ts`), espèces remises en caisse ouverte (entrée) ou avoir contre-passé (dette), audit
  CANCEL. Migration `20261219090000_sale_return_cancelled` (`SaleReturn.cancelledAt`, colonne ajoutée seulement).
  Un retour annulé ne compte plus nulle part (`returnsWhere`, SQL du rapport et de l'accueil, quantités déjà
  rendues, `returnedTtc`, vendus depuis toujours, gardes d'annulation / facturation / modification) ; reste dans
  l'historique et imprimable, marqué annulé. Modifier un bon après annulation de ses retours : les lignes de
  retours annulés sont détachées (`saleLineId` null).
- **Corriger l'encaissé** : `PUT /sales/:id/paid` → `SalesService.correctPaid` : à toute date, même avec retours,
  de « ce qui a déjà été rendu en espèces » à « total − règlements ultérieurs » ; écart en caisse ouverte, échéance
  30 j si dette, audit ancien / nouveau.
- **Modifier un bon** : plus de délai de 3 jours, et le vendeur peut BAISSER son bon (avant : admin seul).
- Droits : retours (avec et sans bon), annulation d'un retour, correction de l'encaissé ouverts au VENDEUR sur SES
  ventes (`sale.create`) ; annuler / supprimer un bon entier reste ADMIN.
- App : bouton « Annuler ce retour » (détail du bon et historique), « Corriger l'encaissé », « Modifier le bon »
  sans délai, « Nouveau retour » et « Retour d'articles » pour le vendeur.
- Preuves (2026-12-19, base PostgreSQL 16 locale) : unit 197/197 ; e2e `sale-edit` + `sale-returns` 21/21 ; suite
  e2e complète 611 OK / 83 KO, les 83 identiques à `fc80e3b` (avant ce jour) = dette connue (tests de règles
  abandonnées) ; `flutter analyze` 0 problème ; `flutter test` 597 OK (92 ignorés).
- **Prochaine étape** : appliquer le patch, `prisma migrate deploy` (automatique au démarrage du conteneur), rebuild.

### Argent de l'admin : CA, marge et historique réservés à l'ADMIN — 2026-12-19 (MEDMEDBEN, Claude)
- Demande MEDMEDBEN : seul l'admin voit son CA, ses marges et son argent ; le vendeur ne voit que SES ventes du jour.
- Serveur : `GET /sales` (+ export) et `GET /sales/returns` → vendeur limité au jour même (période ignorée) ;
  `profitHt` et `summary.marginHt` à `null` hors admin (`SalesService.forViewer`, appliqué à création, détail,
  facture, modification, conversion de devis, liste) ; accueil : vendeur = jour même seulement (plus de
  30 jours ni de meilleurs produits sur 30 jours), dettes clients / fournisseurs = admin seul ;
  `GET /reports/dormant-products` : `sleepingValueHt` et le total à `null` hors admin.
- App : `SalesRights.canSeeProfit` = admin ; `canBrowseHistory` (admin) : période et « Historique des achats »
  d'un client cachés au vendeur ; marge par unité de la fiche produit (Vente) et valeur des dormants : admin.
- Inchangé (à confirmer par MEDMEDBEN) : coût d'achat visible des trois rôles (`cost.read`), solde d'un client,
  caisse ouverte et rapport Z pour le vendeur, `GET /sales/:id` (ses bons, toute date), quantités vendues.
- Tests adaptés SANS être lancés (pas d'installation, demande MEDMEDBEN) : e2e `dashboard`, `dashboard-charts`,
  `list-exports`, `sale-discount-profit`, `product-reports` ; app `sales_screen_test`, `product_reports_screen_test`.
- **Prochaine étape** : lancer `npm test`, les e2e ci-dessus et `flutter test`, puis déployer (pas de migration).

### Suppression d'un bon ; retour sans bon ; logo LOKMAN dans la hero — 2026-12-08 (MEDMEDBEN, Claude)
- **Supprimer un bon** (ADMIN + `sale.cancel`, toute date) : `DELETE /sales/:id` → `SalesService.remove`. Une transaction : stock net (vendu − déjà retourné) remis, argent encore gardé rendu par la caisse ouverte, règlements du bon neutralisés (dette client inchangée), `status ANNULEE` + `deletedAt` (migration `20261207110000_sale_deleted_at`). Masqué de l'historique, des retours et des chiffres ; la ligne reste (numéro de facture sans trou, audit). App : bouton rouge « Supprimer le bon » dans le détail.
- **Retour sans bon** (ADMIN) : `POST /sales/returns` → `SaleReturnsService.createFree` : produits + quantités + prix rendu + date d'achat ; stock remonte, espèces sortent de la caisse, le CA baisse AU JOUR D'ACHAT. `SaleReturn.saleId`/`SaleReturnLine.saleLineId` nullables, nouvelle colonne `SaleReturn.revenueAt` (jour où un retour baisse le CA ; = date du retour pour les anciens) — migration `20261208090000_free_return`. Tous les calculs de retours passent par `BusinessReportService.returnsWhere` (rapport, tableau de bord, résumé de l'historique). App : « Nouveau retour » → « Retour sans bon » (`free_return_dialog.dart`).
- **Site** : logo LOKMAN (médaillon or) à la place du nom dans la hero (desktop, mobile, écran d'ouverture) ; effet « effaceur » retiré (le parallaxe reste).
- Tests : e2e `sale-edit` + `sale-returns` 18/18 (suppression, crédit, retour libre).
- Rappel : la fusion ventes + retours de l'historique (commit 22e08a8) n'apparaît qu'après déploiement (`docker compose up -d --build web backend`).

### Dette du client de passage ; historique ventes + retours ; rapport détaillé — 2026-12-07 (MEDMEDBEN, Claude)

- Client de PASSAGE : il peut garder une dette (vente et modification ; `sale.credit` exigé),
  réglée sur SON bon : `POST /payments/customer` avec `saleId` sans `customerId`
  (`CustomerPayment.customerId` nullable, migration `20261207100000_passer_payment`).
  `GET /sales/:id/payments` = historique du bon. Dette du tableau de bord : passagers compris.
- Modification : encaissé libre (0 → reste dû), remise et prix libres, bon modifié en JAUNE.
- Historique des ventes : retours mêlés aux ventes (tuiles BLEUES, montant en moins), onglet
  « Retours » retiré (« Nouveau retour » dans l'historique), légende des couleurs ; détail du bon :
  prix modifié + tarif, remises, règlements, bouton « Régler ».
- Rapport des ventes : `details` (lignes, articles, panier moyen, prix baissés sous le tarif, bons
  modifiés / annulés, retours, reste à encaisser) et `discounts` (bon par bon : remise, remise sur
  facture, prix baissés).
- Preuves : e2e `sale-edit` 5/5 (dont passager), app 595 OK, unit 197 OK.

### Bon modifiable 3 jours ; tableau de bord replié ; fiche article du site — 2026-12-07 (MEDMEDBEN, Claude)

- **Modification d'un bon** (`PUT /sales/:id`, ADMIN|VENDEUR + `sale.create`, vendeur = ses bons) :
  possible 3 jours après la vente (`SALE_EDIT_WINDOW_MS`), puis le bon est DÉFINITIF. État final
  envoyé ; seuls les ÉCARTS bougent dans UNE transaction : stock (mouvements VENTE / RETOUR_CLIENT
  « Modification TK-… »), espèces (entrée ou rendu dans la caisse ouverte), dette. Numéro TK/FA
  gardé, ancien contenu dans l'audit (`UPDATE`), `Sale.editedAt` (migration
  `20261207090000_sale_edited_at`). Refus : annulé, retours existants, règlements ultérieurs >
  nouveau total, changement de client avec règlements, acompte général qui mettrait le client en
  avance. Coût figé d’origine gardé. BAISSER un bon (moins d’articles, prix plus bas, argent rendu)
  = réservé à l’admin (`sale.cancel`, audit sécu) ; le vendeur peut seulement ajouter.
- App : historique → « Modifier le bon » → panier en mode modification (bandeau orange, lignes
  teintées « Ajouté » / « Avant : N », Devis masqué, bouton « Valider la modification ») →
  dialogue ancien / nouveau total, déjà payé, reste à encaisser ou à rendre.
- Tableau de bord : « À réapprovisionner » replié par défaut (clic pour ouvrir).
- Historique des ventes = rapport des ventes : `GET /sales` rend `summary` calculé par
  `BusinessReportService.salesTotals` (cœur extrait du rapport) — CA net des retours de la période,
  bon modifié recompté au jour de sa vente, annulés exclus, marge comme le rapport. Chaque bon porte
  `returnedTtc` ; annulé ou retourné = tuile ROUGE. Boutons du détail en couleur (retour bleu,
  annulation rouge, modification orange, impression verte). e2e : historique == rapport.
- Site : bouton Retour + fil d'Ariane sur la fiche, fiche 100 % logiciel, nav allégée.
- Preuves : e2e `sale-edit` 3/3, `sale-returns` 9/9, app 595 OK, unit backend OK.
- Dette connue : e2e `sales`, `sync-sales`, `customers`, `cash-sessions` testent des règles
  abandonnées (refus sous le coût, caisse obligatoire, plafond) — à réécrire.
- **Prochaine étape** : déployer (migration à appliquer : `prisma migrate deploy`).

### Site LOOKMAN ELEC géré depuis le logiciel — 2026-12-06 (MEDMEDBEN, Claude)

- Backend (`src/site/`) : fiches (`site.publish`), commandes du site (`site.orders` : statuts À appeler →
  Livrée/Annulée, historique, prix recalculés serveur, liste noire, 3 commandes/24 h max par numéro),
  réglages/vitrine/indicateurs (`site.manage`, admin). Routes publiques `/api/storefront/*` seules
  relayées par Nginx du domaine `lookmanelec.mohamedbennabi.tech`.
- App : « Boutique en ligne » (vert) = onglets Fiches, Commandes (appel, WhatsApp, étapes,
  « Mettre au panier de vente »), Vitrine (ordre + tendances), Indicateurs, Réglages.
- Site (`site/`) : vrai catalogue, panier → vraie commande, bandeau, fermeture, livraison offerte.
- Preuves : e2e site 7 OK, app 595 OK, `npm run build` du site OK.
- **Prochaine étape** : déploiement VPS (DNS, conf Nginx/Traefik, `docker compose up -d --build` infra
  puis site). Audit `security-reviewer` fait : rien de grave ; corrigés : couleur inconnue refusée, plafond 10 commandes/24 h par IP, visites des seules fiches publiées (20/min), `null` ignoré dans les réglages, liste noire tracée dans l’audit. Laissés : numéro CMD séquentiel public, retour en arrière des statuts permis.

### Style industriel au choix (palettes Atelier et Industriel) — 2026-11-10 (MEDMEDBEN, Claude)

- `AppPalette.atelier` (clair : gris béton, orange de sécurité) et `AppPalette.industriel` (sombre :
  graphite, jaune de sécurité), drapeau `industrial` : coins quasi droits (cartes 4 px, champs et
  boutons 3 px, `AppTheme`), fond UNI (pas de taches « liquides »). Rangée « Industriel » dans le
  choix des palettes ; chaque compte garde SA palette.
- Preuves : app analyze + flutter test ; captures 74 (vente, stock, atelier/industriel) et 78 relues.

### Toutes les pages au format « Vente » : dense et professionnel ; logo = Accueil — 2026-11-10 (MEDMEDBEN, Claude)

- Coquille PC : le LOGO « Shino Lighting » ramène à l'accueil (au survol, l'éclair devient une maison) ;
  plus de bouton « Accueil » séparé (`_HomeLogo`, choix MEDMEDBEN).
- Partagé : `GuideSteps` replié en UNE ligne partout (clic pour ouvrir) ; marge d'écran PC 20 → 12.
- Stock : vrai tableau (en-têtes une fois, lignes 42 px, liseré couleur à gauche si rupture/faible) ;
  recherche + filtres chiffrés sur une rangée.
- Achats : commande sur UNE ligne (≥ 900 px) ; période + filtres sur une rangée.
- Transferts : transfert sur UNE bande (n°, produits, piste d'étapes, état, action) ; période + filtres
  sur une rangée.
- Catalogue et Utilisateurs : lignes de tableau resserrées, boutons de ligne compacts.
- Reste à faire du même œil : Clients/Fournisseurs (cartes), Inventaire, Planning, Rapports.
- Preuves : app analyze + flutter test 561 ; captures 18, 26, 32, 12, 04 relues.

### Étiquettes imprimées en « dump » : mauvais pilote — 2026-11-10 (MEDMEDBEN, Claude)

- Cause trouvée sur le poste : la file Windows « Xprinter » utilisait le pilote « Canon G3070 series »
  (port USB002) ; l'imprimante thermique recevait le langage d'une jet d'encre → lignes de caractères.
  Files « Xprinter », « Smart », « Canon G3070 series » bloquées en « suppression en attente » avec des
  travaux coincés. À faire SUR LE POSTE (admin) : vider le spouleur, supprimer ces files, installer le
  pilote Xprinter du fabricant, régler la taille d'étiquette, calibrer, re-choisir l'imprimante dans
  l'app.
- App : `isOfficeDriver` (pdf_printing.dart) ; « Mon profil → Imprimantes » montre le pilote et AVERTIT
  si une imprimante d'étiquettes/tickets a un pilote de bureau ou générique. Test ajouté.

### Vente : écran au maximum, alertes compactes ; Accueil dans la barre du haut — 2026-11-10 (MEDMEDBEN, Claude)

- Alertes du panier (rupture, à perte, sans prix, remise) : UNE ligne chacune (`_CartNotice`), texte
  entier en infobulle, ✕ pour la masquer (réapparaît si le texte change).
- Tuiles produits : basses (76 px), sans vignette (photo dans la fiche ⓘ), nom sur 2 lignes, prix +
  quantité au panier + point de stock ; ~5 par rangée sur un écran 1440. Marges et écarts de la page
  Vente réduits (8 px), barre des pages (Vente/Devis) plus fine.
- Coquille PC (thème verre) : bouton « Accueil » dans la barre du haut sur toutes les pages ; l'encoche
  latérale porte Paramètres, Palette de couleurs, Mon profil. Barre du haut 50 px, marges réduites.
- Preuves : app analyze + flutter test (2 tests adaptés : Accueil en haut, alerte masquable) ;
  capture 21d (rupture) relue.

### Vente : bouton « infos » sur chaque produit ; panier encore plus compact — 2026-11-10 (MEDMEDBEN, Claude)

- Correction de la demande du 09/11 : c'était un bouton INFOS PRODUIT, pas un bouton vendeur. Le
  bouton vendeur (`seller_card.dart`) est retiré de la Vente ; la photo des comptes (admin) reste.
- Tuile produit : ⓘ en haut à droite → `ProductInfoPanel` (photo, prix de vente / d'achat / marge,
  stock Magasin et Dépôt, emplacement, seuil, code-barres copiable, fournisseur) + « Ajouter au
  panier ». Toucher le nom d'une ligne du panier ouvre la même fiche (téléphone compris).
- Serveur : `ProductDto.mainSupplierName` (nom du fournisseur principal, lisible par tous — décision
  du 2026-11-10). App : clé du curseur catalogue → `catalog.cursor.v2` (re-téléchargement complet une
  fois, pour recevoir ce nom).
- Panier (poste) : total et Encaisser sur UNE ligne en bas → une rangée de plus pour les articles.
- Preuves : backend tsc + eslint + jest (183/184 en lot, `import.spec` passe seul : délai sous charge) ;
  app analyze + flutter test 560 ; captures 21 et 21b (fiche infos) relues. La capture 21c échouait
  déjà avant (n'y choisit pas l'acheteur).

### Vente façon logiciel de caisse ; photo du vendeur ; pages visibles — 2026-11-09 (MEDMEDBEN, Claude)

- **Photo du compte** : `User.photoKey` (migration `20261109090000_user_photo`), `hasPhoto` dans
  `AuthUserDto`/`UserDto`. Admin : `POST|DELETE|GET /users/:id/photo` (type vérifié sur les octets,
  audité) ; chacun : `GET /auth/me/photo`. App : « Ajouter / Changer / Retirer la photo » dans le menu
  d'un compte (Utilisateurs), `UserAvatar` (photo ou initiales).
- **Vente** : bouton vendeur (photo + prénom + ⓘ) en tête du panier → fiche « Ma session » (photo en
  grand, rôles, contact, ventes et total du jour, caisse, « Changer de compte ») — `seller_card.dart`.
- **Panier** : un seul panneau de haut en bas, plus large (40 % de l'écran, 440–680 px) : vendeur +
  caisse (pastille) en tête, acheteur, lignes sur UNE bande dès 360 px, puis total et encaissement.
  Grille produits plus dense (tuiles 172 × 134), légende de stock retirée (le point de couleur suffit).
- **Pages visibles** : `SectionTabs` (Vente/Devis, Stock/Inventaire, Achats/…) en boutons à contour,
  toujours visibles, téléphone compris (plus de menu caché dans le titre) ; `PillTabs` (onglets
  internes) : onglet actif plein en couleur d'accent, téléphone en segments icône + libellé.
- Preuves : backend tsc + eslint + jest 184/184 ; app analyze propre + flutter test 560 (un test
  « Ma session » ajouté, un test caisse adapté à la pastille) ; captures 21/22 (vente PC et téléphone)
  relues.
- **Prochaine étape** : même traitement pour les autres écrans (Stock, Catalogue, Achats, Transferts,
  Inventaire, Clients).

### Caisse : plus de blocage ; revue hors ligne / en ligne — 2026-11-08 (MEDMEDBEN, Claude)

Problème : « la caisse s'ouvre (notif) mais l'état ne change pas, je ne peux pas vendre ».
- Causes : (1) l'écran Vente refusait d'encaisser tant que la caisse était « fermée » (bouton remplacé
  par « Ouvrir la caisse pour encaisser ») ; (2) l'app masquait la caisse renvoyée par le serveur si la
  date de l'APPAREIL différait (`todaysCash` appliqué à la réponse serveur) ; (3) hors ligne sans état
  connu, on ne pouvait pas ouvrir.
- Corrigé : le serveur fait foi (`todaysCash` seulement sur l'état local) ; plus aucun refus « Ouvrez la
  caisse » (vente, conversion de devis, règlement client) côté app ; côté serveur
  `CashSessionsService.ensureOpenSession` OUVRE la caisse (fond 0) si besoin pour vente, règlement,
  contre-passation, retour ; `cashSessionId` facultatif aussi au sync. Ouverture hors ligne toujours
  proposée ; au sync elle rejoint la caisse déjà ouverte en ligne (montant serveur = référence).
- Revue hors ligne / en ligne : les handlers de sync utilisent le MÊME cœur que les routes (droits et
  règles identiques) — pas d'écart. Bornes hors ligne relevées : 2000 opérations en file, 7 jours
  (app `AppConfig` + serveur `MAX_OFFLINE_MS`).
- Preuves : backend tsc + eslint ; jest 181/184 en lot complet — `import.spec` dépasse le délai sous
  charge mais passe seul (42/42 sur `common/export`) ; app analyze propre + flutter test (6 tests
  adaptés aux nouvelles règles), tout passe.
- **Prochaine étape** : simplifier les écrans (Stock, Catalogue, Achats, Transferts, Inventaire, Clients).

### Simplification des règles : réception, achats, pertes, transferts — 2026-11-07 (MEDMEDBEN, Claude)

Demande : « simplifier comme pour la vente ». Choix de MEDMEDBEN : réception libre, achats sans
confirmation, pertes sans validation, transferts simplifiés.
- Réception (`receptions.service.ts`) : un BC BROUILLON ou COMMANDÉE se réceptionne (plus besoin de le
  confirmer) ; réception hors commande permise à tout compte qui réceptionne (plus admin seul) ;
  surlivraison acceptée. App : `isReceivable`, plus de plafond « Au plus » à la réception ; après un
  nouveau BC, « Réceptionner maintenant ».
- Pertes (`stock.service.ts`) : appliquées aussitôt pour tous (plus d'attente de validation admin). Les
  anciennes pertes en attente gardent leurs boutons Valider/Refuser ; filtre « en attente » retiré.
- Transferts : préparer plus que demandé est permis ; nouvel **envoi direct** `POST /transfers/direct`
  (ADMIN/MAGASINIER + `transfer.prepare`) : transfert créé déjà REÇU, mouvements sortie dépôt / entrée
  magasin dans la même transaction, idempotent (`clientMutationId`). Le stock du dépôt peut être dépassé
  (ledger : `TRANSFER` exempté de l'anti-négatif, comme `SALE`) — CLAUDE.md règle 9 amendée. App : action
  « Envoi direct au magasin » (en ligne seulement).
- Preuves : backend tsc + eslint + jest 184/184 ; app analyze propre + flutter test (4 tests adaptés
  aux nouvelles règles, tout passe). e2e réceptions/pertes/transferts à adapter avec le reste (Docker).
- **Prochaine étape** : simplifier TOUS les écrans (Stock, Catalogue, Achats, Transferts, Inventaire,
  Clients) comme la Vente : actions regroupées, panneaux clairs, moins de boutons visibles.

### Codes-barres internes en EAN-8, étiquettes lisibles au téléphone — 2026-11-07 (MEDMEDBEN, Claude)

- `internalBarcode` : EAN-8 `2` + séquence sur 6 chiffres + clé (ex. 20000011) au lieu de l'EAN-13
  2000000000015 ; les anciens codes EAN-13 internes restent valables (lus, imprimés en EAN-13).
  `symbology` reconnaît l'EAN-8. Image à 6 px par barre (nette).
- Étiquettes (`labels.ts`) : barres à 0,4 mm par barre élémentaire (moins si l'étiquette l'impose),
  CENTRÉES avec du blanc de part et d'autre, proportions d'un vrai code-barres, posées au-dessus du code.
  Vérifié sur des étiquettes d'exemple (rouleau 50 × 30 mm et planche A4).
- Preuves : backend tsc + eslint + jest. e2e produits (code 20… à 13 chiffres attendu) à adapter avec le
  reste des e2e (Docker).

### Vente : moins de refus, caisse UNIQUE partagée — 2026-11-07 (MEDMEDBEN, Claude)

- **Caisse unique** (CLAUDE.md règle 12 amendée) : `lockOpenSession` ne filtre plus par compte ; ouverture =
  verrou global, une caisse déjà ouverte est REJOINTE (plus de CASH_SESSION_ALREADY_OPEN) ; `current` et le
  tableau de bord lisent LA caisse ouverte ; tout compte habilité la voit/la clôture ; une vente ou un
  règlement fait sur une caisse clôturée depuis entre dans la caisse ouverte (plus de CASH_SESSION_CLOSED).
- **Plus de refus** (règle 13 amendée) : prix sous le coût, remise au-delà de la marge, remise d'un vendeur
  (`sale.discount` donné au VENDEUR), tarif changé (SALE_TOTAL_CHANGED), total annoncé différent, encaissé >
  total (ramené au total), plafond de crédit, échéance absente/passée (30 jours par défaut) → la vente PASSE.
  Restent refusés : produit sans aucun prix, remise > montant (net négatif), caisse non ouverte pour des
  espèces, crédit sans client identifié, client/produit introuvable.
  Bug corrigé : sans coût connu, le plancher = le prix → AUCUNE remise sur facture n'était possible.
- App : prix libre (avertissement « sous le prix d'achat »), remise bornée par la ligne / le total, bandeau
  « Sous le prix d'achat : … la vente passera quand même, à perte », bouton Remise pour tout vendeur.
- Preuves : app analyze 0 + tests ; backend tsc + eslint + jest 184.
- **À FAIRE (prochaine étape)** : e2e backend NON adaptés ni exécutés (Docker arrêté sur ce PC) — ~29
  assertions sur les anciens refus dans `test/sales`, `quotes`, `sync-sales`, `sync-payments`, `sync-cash`,
  `cash-sessions`, `confreres`, `sale-discount-profit` (PRICE_BELOW_COST, CREDIT_LIMIT_EXCEEDED,
  CASH_SESSION_ALREADY_OPEN/CLOSED, SALE_TOTAL_CHANGED, DISCOUNT_NOT_ALLOWED, dueDate) : démarrer Docker,
  `npm run test:e2e`, adapter aux nouvelles règles.

### Bug : la raison d'un refus de vente n'était jamais affichée — 2026-11-07 (MEDMEDBEN, Claude)

- « Vente refusée » sans dire pourquoi : la pastille d'erreur marquait `lastFeedbackBurst`, et
  `FeedbackMessenger` avalait le message suivant (la RAISON) comme doublon. Désormais seule une pastille de
  RÉUSSITE marque le doublon ; la pastille de refus porte aussi la raison (`detail`).
  Test : `feedback_messenger_test.dart` « après un refus, la raison s'affiche quand même ».
- Rappel : depuis `receivedAmount`, une app à jour envoie ce champ ; un serveur PAS à jour le refuse
  (`forbidNonWhitelisted`) → mettre à jour le backend en même temps que les apps.

### Ticket : remise, montant reçu, monnaie rendue ; lenteurs (3e passe) — 2026-11-07 (MEDMEDBEN, Claude)

- **Ticket** : `Sale.receivedAmount Int?` (migration `20261107120000_sale_received_amount`, colonne facultative)
  ; `CreateSaleDto.receivedAmount` (ignoré s'il est < `paidAmount`) ; l'app envoie les espèces remises.
  Documents : « Montant avant remise » + « Remise » (somme des remises de lignes, remise sur facture
  comprise) ; ticket : « Montant reçu » + « Monnaie rendue » ; une seule signature (« Le vendeur »), à droite.
  Colonnes élargies (prix unitaire, remise, référence). Ticket d'exemple généré et vérifié.
- **Lenteurs** : transitions de page 800 ms (« fade forwards ») → fondu de 300 ms (`_QuickFade`) ; plus de flou
  d'arrière-plan NULLE PART (tuiles de l'accueil, barres) — voile plus couvrant ; version web compilée en
  **WebAssembly** (`--wasm`, Dockerfile.web) — vérifié : skwasm chargé, écran de connexion sans erreur.
- Preuves : app analyze 0, 558 tests ; backend tsc + eslint OK, jest 184. e2e non exécutés (Docker arrêté).

### Identité Shino Lighting par défaut sur les documents — 2026-11-07 (MEDMEDBEN, Claude)

- Le ticket sortait avec « Magasin » sans adresse ni téléphone : ni Paramètres ni `.env` n'étaient remplis.
  `STORE_DEFAULTS` (store-settings.ts) : Shino Lighting, Oran Millenium, 0541487530 — dernière valeur de
  repli après Paramètres puis `.env`. e2e settings adapté (non exécuté : Docker arrêté sur ce PC).
- Preuves : backend tsc + eslint OK.

### Animations sans saccade ni vibration — 2026-11-07, 2e passe (MEDMEDBEN, Claude)

- Retour : lags, « image qui vibre », transitions lentes. Corrigé :
  - fonds animés de nouveau à la cadence de l'écran (le 20 i/s de la 1re passe avançait par sauts =
    vibration) ; `ThrottledListenable` supprimé ; lueurs du fond « signal » sans flou (trait large
    translucide) ; **lumières éteintes par défaut** (rien ne tourne en permanence, choix gardé par compte) ;
  - `springCurve` sans dépassement, repère glissant en 300 ms, re-mesuré seulement s'il bouge de > 0,5 px ;
  - changement d'écran / de rubrique (poste, téléphone, rubriques) : fondu de 160 ms, sans glissement ;
  - encoche : repli en 320 ms sans rebond (le contenu suit).
- Preuves : analyze 0, 558 tests.

### Ticket de caisse = document A4 « TICKET » — 2026-11-07 (MEDMEDBEN, Claude)

- `renderSaleDocument` : plus de rouleau thermique ; le ticket est un document complet au gabarit du devis,
  titré « TICKET » (le distingue de la FACTURE), au format des documents (A4 par défaut). `renderTicket`
  supprimé. Paramètres : le choix « Tickets de caisse » est retiré (le ticket suit les documents) ; le champ
  `ticketPaper` reste dans l'API, ignoré.
- Preuves : backend tsc + eslint OK, jest 184 tests ; app analyze 0, settings_screen_test OK ; ticket
  d'exemple généré et vérifié.

### Fluidité, vente au-delà du stock, documents A4 modernes, nom Shino Lighting — 2026-11-07 (MEDMEDBEN, Claude)

- **Fluidité** (l'app ralentissait depuis les animations) : fonds animés (liquide, signal) redessinés à
  20 images/s (`ThrottledListenable`, motion.dart) ; taches du fond liquide en dégradé radial au lieu d'un
  flou de rayon 90 ; dans le NAVIGATEUR, plus de flou d'arrière-plan (`_maybeBlur`, glass.dart ;
  confirmation animée) — voile plus couvrant à la place ; `Appear` n'anime que les 12 premières cartes d'un
  écran (pas celles construites au défilement) et, une fois finie, rend la carte sans couche.
- **Vente au-delà du stock** (décision MEDMEDBEN, règle 9 amendée dans CLAUDE.md et la spec) : le serveur
  accepte une VENTE même si le stock devient négatif (`stock-ledger.service.ts`) ; les autres sorties restent
  refusées. App : l'avertissement reste (fenêtre « L'ajouter quand même », bandeau orange) mais Encaisser/F9
  ne sont plus bloqués ; le devis l'accepte comme avant. e2e `sales.e2e-spec.ts` adaptés (NON exécutés ici :
  Docker arrêté sur ce PC).
- **Documents** : gabarit unique `business-document.ts` refait — pastille aux initiales, nom, coordonnées ;
  titre en grand ; bande de références ; parties à filet noir ; tableau à en-tête noir sans quadrillage ;
  total en bande noire ; somme en lettres ; signatures en bas de page (la feuille est remplie). Noir et blanc.
  Ticket de caisse en A4 par défaut (`PRINT_DEFAULTS.ticketPaper`). Vérifié sur un devis d'exemple généré.
- **Nom** : « Shino Lighting » (titre de l'app, connexion, barre du poste, fenêtre Windows, Android, web).
  `infra/.env.example` : STORE_NAME=Shino Lighting, STORE_ADDRESS=Oran Millenium, STORE_PHONE=0541487530.
- Preuves : app analyze 0, 558 tests ; backend tsc OK, jest stock/sales/sync/pdf OK.

### Version web : plus de cache qui bloque l'iPhone — 2026-10-30 (MEDMEDBEN, Claude)

- Cause : le « service worker » Flutter (cache hors ligne, `offlineFirst` par défaut) servait l'ancienne
  version avant la nouvelle ; Safari (écran d'accueil) la gardait des jours.
- `app/Dockerfile.web` : `flutter build web --pwa-strategy=none` (plus de service worker).
  `app/web/flutter_service_worker.js` : script d'effacement — chez ceux qui ont l'ancien, il vide les caches,
  se désinscrit et recharge la page.
- Contrepartie : le site web a besoin du réseau pour s'OUVRIR (les données hors ligne restent).
- Non vérifié ici : build web local interrompu ; à constater au prochain `docker compose up -d --build web`.

### Animations fluides — 2026-10-29 (MEDMEDBEN, Claude)

- `ui/widgets/motion.dart` : `SlidingSelection` (le repère de sélection GLISSE, positions mesurées après mise
  en page, courbe ressort `springCurve`), `Appear` (fondu + montée, `delay` pour une cascade). Respecte
  « réduire les animations ».
- Appliqué : pastille de verre de la barre du téléphone (icône qui grossit), carte de l'onglet actif des
  `PillTabs`, soulignement des `SectionTabs` + rubrique qui arrive en fondu ; cartes `AmpereTappable` qui
  apparaissent ; « Actions ▾ / Filtres ▾ / rubriques ▾ » qui se déplient en fondu ; page « Plus » en
  cascade ; chiffre d'affaires de l'accueil qui compte jusqu'à sa valeur ; transitions de pages
  `FadeForwardsPageTransitionsBuilder` partout.
- Preuves : analyze 0, 558 tests ; captures 22, 52, 53.

### Recherche à l'envers corrigée, Catalogue/Stock allégés, ambiance au téléphone — 2026-10-29 (MEDMEDBEN, Claude)

- Bug terrain « led » → « del » (navigateur du téléphone) : `SearchField` (page_kit.dart) remet le curseur en
  fin de texte si sa position se perd ; utilisé par les recherches Catalogue, Stock, Vente, Historique,
  Utilisateurs. Non reproductible en test widget (propre au navigateur) : `search_field_test.dart` vérifie la
  protection.
- Téléphone : Catalogue — recherche pleine largeur, « + » carré, Étiquettes/Sélectionner dans « ⋯ », import
  au poste seulement, compteurs sur une ligne qui défile, actions d'un produit dans « ⋯ »
  (`ProductRowActions`). Stock — « DISPO. ». `GuideSteps` replié en une ligne (Transferts, Achats…).
- Ambiance au téléphone : fond liquide (thème verre) et LED de fond ; « Lumières » et « Thème » dans
  l'encoche latérale (`LightsPanel`/`PalettePanel` déplacés dans ui/widgets/ambiance_panels.dart, partagés
  avec le poste ; pastilles de palette à la ligne).
- Captures-outils réparées (`_tapShown`, `_viaSection`) + 51, 53, 54, 55.
- Preuves : analyze 0, 558 tests ; captures téléphone vérifiées.

### Téléphone : barre de verre flottante, sans loupe — 2026-10-29 (MEDMEDBEN, Claude)

- `MobileShell` : `extendBody: true` — le contenu défile SOUS la capsule de verre (plus de bande en pied).
  Bouton rond de recherche retiré (`GlassRoundButton` et `BottomIsland.side` supprimés) : 4 onglets.
- `withNavBar(context, padding)` (page_kit.dart) : ajoute la hauteur de la barre au bas des listes de page
  (28 listes + page « Plus » + Vente panier vide) ; zone de paiement de la Vente : fond sous le verre,
  contenu au-dessus. Encoche latérale remontée (`bottom: 260`). Voile clair allégé.
- Preuves : analyze 0, 557 tests ; captures 22, 47, 48.

### Téléphone : barre de verre de l'image, encoche latérale, Vente allégée — 2026-10-29 (MEDMEDBEN, Claude)

- Barre du bas = capsule de verre dépoli de l'image fournie (`_frost`/`_Frosted`, glass.dart) + bouton rond
  « Rechercher un produit » (Catalogue, sinon Scanner).
- Encoche noire au bord DROIT (`SideIsland(right: true)`, painter en miroir), repliée en languette par
  défaut : les actions rapides (Nouvelle vente, Scanner, Ajout produit, Transferts selon droits).
- Rubriques d'une destination (Vente / Devis…) choisies depuis le TITRE (`_SectionTitle`) ; `SectionTabs`
  n'affiche plus sa rangée d'onglets sous 600 px.
- Vente téléphone : rubrique ▾ et caisse (pastille + menu : entrée, sortie, prélèvement, clôturer) sur une
  ligne ; plus de titre « Ticket » ; Remise / Devis / Vider dans « ⋯ » à côté du bouton principal.
- Tests adaptés (sales_screen_test à 500 px). Preuves : analyze 0, 557 tests ; captures 19, 22, 48, 49.

### Téléphone : capsule de verre, actions rapides, rubriques repliées — 2026-10-29 (MEDMEDBEN, Claude)

- Barre du bas : capsule de verre dépoli (`BottomIsland`, onglet actif sur pastille claire) + bouton rond
  ⚡ `GlassRoundButton` → menu « Actions rapides » (`_QuickActions`, selon les droits).
- Sous 600 px : `PillTabs` → un bouton « rubrique en cours ▾ » (`_CompactTabs`) ; `ActionGrid` → action
  principale + « Actions · n ▾ » ; `StatGrid` → filtre en cours + « Filtres · n ▾ » (`_Expandable`,
  page_kit.dart). Clés `deplier-…-ferme|ouvert` ; helper de test `revealAll` (test/support/fakes.dart).
- Vente mobile : plus d'`autofocus` sur la recherche (le clavier ne monte plus à l'ouverture).
- `StatTile` : libellé tronqué au lieu de déborder sur petit écran.
- Preuves : analyze 0, 557 tests ; captures 19, 22, 48, 49 vérifiées.

### Version téléphone allégée, façon appli bancaire — 2026-10-29 (MEDMEDBEN, Claude)

- `MobileShell` : barre du bas en ENCOCHE iOS (`BottomIsland`/`IslandTab`, glass.dart) — bloc noir collé au
  bord bas, raccords concaves, onglets ronds (actif au dégradé). 4 onglets max ; « Plus » ouvre une PAGE
  (`_MorePage`) : carte du compte + fonctionnalités groupées par thème (Ventes, Stock et achats, Suivi,
  Équipe, Compte), retour par flèche. L'ancienne feuille « Plus » est retirée.
- Accueil mobile : boutons ronds (Nouvelle vente, Scanner, Ajout rapide), carte « solde » du chiffre
  d'affaires (`_SalesHero`), chiffres en carrousel horizontal (`_Carousel`), puis le reste.
- Plus léger : `fieldHeightMobile` 46, `listRowMin` 50 ; `PillTabs` sur une ligne qui défile ; ligne du
  panier sur deux rangées sous 440 px (nom entier, puis gestes).
- Tests : `shell_test` (BottomIsland/IslandTab), `sales_screen_test` (onglet amené à l'écran avant le clic).
  Captures 46, 47, 48, 22.
- Preuves : analyze 0, 557 tests ; captures vérifiées.

### Notifications du bas remplacées par des effets — 2026-10-29 (MEDMEDBEN, Claude)

- `ui/widgets/feedback_messenger.dart` : `FeedbackMessenger` (sous-classe de `ScaffoldMessenger`, posée dans
  `main.dart`) intercepte TOUS les `showSnackBar` (43 appels) : effet en haut de l'écran, ton déduit du
  message (réussi vert = rebond ; refusé rouge = tremblement ; en attente ambre = rotation), icône selon
  l'action (caisse, impression, suppression, réception, envoi…), barre du temps, bouton utile gardé
  (« Imprimer le bon »), pas de doublon après une pastille `showFeedbackBurst` (< 1,5 s). Une barre
  invisible et immédiate tient le contrat de `showSnackBar`.
- Les tests d'écran gardent les SnackBar (leur propre MaterialApp) : aucun test à adapter.
  `feedback_messenger_test.dart` (2 tests + captures 99a/99b).
- Preuves : analyze 0, 557 tests ; captures vérifiées.

### Vente : panneaux sans titres, panier jusqu'en haut — 2026-10-29 (MEDMEDBEN, Claude)

- `_SalePanel` réduit au cadre (fond, filet, ombre) ; plus de titres « Articles / Ticket / Paiement ».
- Onglets de la Vente dans la colonne de gauche : la caisse puis le panier montent jusqu'en haut à droite.
  Marges et écarts réduits. Le nombre d'articles passe dans « ARTICLES · n ».
- Preuves : analyze 0, 555 tests ; captures 21 et 52 vérifiées.

### Vente en panneaux numérotés — 2026-10-29 (MEDMEDBEN, Claude)

- `_wideBody` (poste) : ① Articles (recherche, catégories, légende, grille) | caisse en bandeau, ② Ticket
  (sections ACHETEUR et ARTICLES, en-tête « QTÉ · TOTAL ») , ③ Paiement. `_SalePanel` (en-tête : pastille
  d'étape au dégradé de la palette, icône, titre, sous-titre, indicateur ; filet ; ombre douce), `_SectionHeading`,
  `_ticketLines`. Mobile inchangé (`_ticketBody`).
- Preuves : analyze 0, 555 tests ; captures 21 (sombre) et 52 (clair) vérifiées.

### Encoche réductible + Vente sans séparations noires — 2026-10-29 (MEDMEDBEN, Claude)

- Vente : séparations noires retirées (MEDMEDBEN n'a pas aimé) — retour aux filets fins.
- `SideIsland(collapsed:, onToggle:)` : bouton « Réduire » sous les boutons ; réduite = languette noire de
  16 px avec poignée (survol : elle s'allonge), un clic la redéploie. Mouvement `easeOutBack` 520 ms, contenu
  en fondu/échelle, la page glisse (`AnimatedPadding`). État non mémorisé (se rouvre au redémarrage).
- Capture 98 (encoche réduite).
- Preuves : analyze 0, 555 tests ; captures 95, 97, 98 vérifiées.

### Confirmations animées, filtres ≠ actions, cadre noir — 2026-10-29 (MEDMEDBEN, Claude)

- `ui/widgets/feedback_burst.dart` : `showFeedbackBurst(context, kind, titre, detail:)` — pastille au centre
  (succès vert : rebond + coche tracée + onde ; en attente ambre ; refus rouge qui tremble), une seule
  animation de 1,6 s qui se retire seule (aucune minuterie). Branché sur : vente encaissée / hors ligne /
  refusée, changements de statut Achats et Devis, actions de Transferts.
- Caisse : tuile qui rebondit à l'ajout, ligne de panier qui glisse en place (`_AppearIn`), total qui défile.
- Filtres = pilules au fond doux + symbole entonnoir (`StatTile`, `StatGrid`, `chipTheme` en stade) ; choisi :
  contour accent + coche. Actions = boutons rectangulaires avec léger relief (`ActionTile`).
- `ScreenFrame` (glass.dart) : cadre noir de 6 px autour de l'écran, l'encoche en fait partie.
- Vente (essai) : séparations noires de l'épaisseur du cadre (catalogue | ticket, ticket / paiement),
  panneaux arrondis.
- `appuild` supprimé (disque plein) : recompiler l'app Windows (`flutter build windows`).
- Preuves : analyze 0, 555 tests ; captures 21, 95, 97 vérifiées.

### Style « verre » étendu à toutes les palettes — 2026-10-29 (MEDMEDBEN, Claude)

- `AmpereColors.isGlass` = vrai pour toutes les palettes ; `accentGradient` = accent → `vizAlt` de la palette.
  `glass.dart` : taches du fond liquide aux couleurs de la palette (accent, vizAlt, info), verre clair (voile
  blanc) ou sombre (voile de la surface + filet clair) ; encoche identique, bouton actif au dégradé de la
  palette. Coquille : textes posés sur l'accent en `onAccent` (lisibles sur Néon/Synthwave).
- Le fond liquide ne bouge que lumières allumées (`signalBackgroundProvider`) — immobile sinon (et en test).
- `shell_test.dart` : le retour à l'accueil passe par l'encoche (infobulle « Accueil »).
- Preuves : analyze 0, 555 tests ; captures 45, 70-73 vérifiées.

### Thème blanc « verre » iOS/macOS — 2026-10-28 (MEDMEDBEN, Claude)

- Palette **Clair** seulement (`AmpereColors.isGlass`) : fond #EEF2F8, accent bleu iOS #2563EB, encres slate.
  `ui/widgets/glass.dart` : `LiquidBackground` (3 taches floues bleu/indigo/cyan qui dérivent, 14 s, fixe si
  moins d'animations), `Glass` (verre dépoli : flou + voile blanc + filet + ombre), `SideIsland` (encoche
  noire au bord gauche, raccords concaves, boutons ronds Accueil / Paramètres / Mon profil, infobulles),
  `glassAccent` (dégradé bleu → indigo).
- Coquille : fond liquide, barre du haut flottante en verre (logo dégradé, « Gestion magasin › page »), pas
  de bouton « Accueil » (l'encoche le porte) ; tuiles et cartes « Aujourd'hui » en verre, mises en avant en
  dégradé ; avatar en dégradé. Cartes du thème translucides (`cardTheme`). Autres palettes inchangées.
- Captures 95-97 (accueil, Stock, Vente en verre).
- Preuves : analyze 0, 555 tests ; captures vérifiées.

### Panneaux d'actions lisibles + fiche produit simplifiée — 2026-10-28 (MEDMEDBEN, Claude)

- `ui/widgets/action_option.dart` : `ActionOption` remplace `SimpleDialogOption` dans les panneaux d'actions
  (Devis, Tâches, Signalements, Achats, Transferts) : icône dans une pastille au ton de l'action (vert avancer,
  rouge annuler/supprimer, bleu info), libellé net, flèche ; l'étape conseillée mise en avant. Valeurs
  renvoyées inchangées.
- Fiche produit (`product_form.dart`) : grande fenêtre CENTRÉE au poste (`openFormPanel(centered: true)`,
  920 px) ; « L'essentiel » (désignation*, unité, prix, stock de départ) | « Identification » (référence*
  pré-remplie `P…` modifiable — le serveur l'exige —, code-barres, catégorie, marque) ; « Plus de détails »
  repliable (photo, fournisseur, emplacement, seuil, prix d'achat, options, description), ouvert en
  modification. Textes d'aide réduits. Champs repérés par `ValueKey('champ-…')` ; tests adaptés.
- Preuves : analyze 0, 555 tests ; captures 90 (fiche produit) et 91 (actions transfert) vérifiées.

### Rubriques regroupées en sections + ascenseur LED — 2026-10-28 (MEDMEDBEN, Claude)

- `navigation.dart` : `destinationsFor` (les DROITS) inchangé ; nouveau `menuFor` qui regroupe pour les
  coquilles — Vente (+ Devis), Stock (+ Inventaire), Achats (Commandes, Réappro, Fournisseurs), Rapports
  (Produits, Activité commerciale), Utilisateurs (Comptes, Historique des actions), Notifications (+
  Signalements). Une section réduite à une rubrique reste une rubrique. `locate()` : un raccourci vers une
  sous-rubrique ouvre la section sur le bon onglet (`sectionIndexProvider`).
- `ui/widgets/section_tabs.dart` : barre d'onglets soulignés, fine, au-dessus de la rubrique. Poste ET mobile.
- Écran d'accueil : 13 tuiles au lieu de 21 ; l'aide d'une section liste ses onglets. Ascenseur à l'extrême
  droite (liste pleine largeur, contenu centré), style LED (`_LedScrollbar`, accent, rail allumé).
- Tests : `navigation_sections_test.dart` (aucune rubrique perdue, onglet visé) ; captures 80, 81.
- Preuves : analyze 0, 555 tests ; captures accueil, Achats, Utilisateurs vérifiées.

### LED continues, palette Rubis, cartes visibles en sombre — 2026-10-28 (MEDMEDBEN, Claude)

- `signal_background.dart` : rubans de LED CONTINUS (ligne fine + lumière qui glisse, halo) ; les vumètres à
  segments sont remplacés par des barres de LED continues (tubes 5 px, dégradé, point chaud) dans les coins.
- `palettes.dart` : « Aurore » (rose) devient « Rubis » (rouge cramoisi #D7263D) ; une ancienne valeur stockée
  `aurore` retombe sur Clair/Bleu nuit.
- Sombres (Bleu nuit, Néon, Synthwave) : surfaces et filets un peu plus clairs ; `AmpereColors.cardGradient`
  (léger dégradé, `null` en clair) via `SurfaceCard` (page_kit) sur les cartes de l'accueil et du tableau de
  bord, et sur les tuiles / cartes « Aujourd'hui » de l'écran d'accueil.
- Preuves : analyze 0, 553 tests ; captures 70-73 vérifiées.

### Palettes au choix + réglages des LED — 2026-10-28 (MEDMEDBEN, Claude)

- `ui/theme/palettes.dart` : `AppPalette` = Clair, Menthe, Aurore (clairs) · Bleu nuit, Néon, Synthwave
  (sombres). Chacune : `AmpereColors` + couleurs de LED. `paletteProvider` (par compte, réglages locaux) ;
  `null` = suit `themeModeProvider` (Clair / Bleu nuit). Choisir une palette règle aussi clair/sombre.
  `AppTheme.desktop/mobile` acceptent `colors:` ; `main.dart` applique `currentPalette(ref)`.
- Barre du haut : le soleil/lune devient « Palette » (panneau de pastilles Clairs / Sombres) ; l'ampoule
  « Lumières » ouvre : marche/arrêt, couleur des LED (Palette, Arc-en-ciel, Cyan, Magenta, Vert néon, Ambre),
  ambiance (Douce / Normale / Vive). `ledStyleProvider` gardé par compte. Profil : l'interrupteur sombre
  choisit Bleu nuit / Clair.
- Captures 70-79 (palettes, menus) ; tests de persistance dans `signal_background_test.dart`.
- Preuves : analyze 0, 553 tests ; captures vérifiées.

### Fond animé : barres de LED (remplace les ondes) — 2026-10-28 (MEDMEDBEN, Claude)

- Même fichier/interrupteur (`signal_background.dart`, `signalBackgroundProvider`). Dessin : rubans de diodes
  (8×3 px, pas de 14 px) le long des bords — sous la barre du haut, en bas, et deux verticaux sur les côtés —
  parcourus d'un chenillard ; deux vumètres de LED (8 colonnes × 16 segments) dans les coins du bas. Couleurs
  en cycle pervenche → turquoise → violet ; halos doux ; boucle de 36 s sans raccord.
- Preuves : analyze 0, 552 tests ; captures 60 (sombre) et 61 (clair) vérifiées.

### Fond animé « signal électrique » — 2026-10-28 (MEDMEDBEN, Claude)

- `ui/widgets/signal_background.dart` : 4 ondes fines (1,4 px + halo), salves qui les parcourent, couleurs en
  fondu pervenche → turquoise → violet, bords fondus ; boucle de 36 s sans raccord ; `RepaintBoundary`,
  `IgnorePointer` ; image fixe si le système demande moins d'animations. Plus discret en clair.
- Poste seulement, derrière tout l'écran (`DesktopShell`). Bouton « activity » dans la barre du haut :
  allumé par défaut, éteignable, choix gardé par compte (`signalBackgroundProvider`, réglages locaux).
- Tests : `signal_background_test.dart` (choix gardé) ; fond éteint dans `shell_test` et les captures (une
  animation sans fin bloque `pumpAndSettle`) ; captures 60/61 le montrent figé, en sombre et en clair.
- Preuves : analyze 0, 552 tests ; captures 60 et 61 vérifiées.

### Thème sombre « bleu nuit » — 2026-10-28 (MEDMEDBEN, Claude)

- Remplace le noir zinc du 2026-10-27. Quatre couleurs de base : Nuit #0B1020 (fond), Ardoise #131A2B→#232D45
  (surfaces/filets #24304A), Pervenche #5B7CFA (accent, texte blanc), Brume #E6EBF5→#7A869F (textes). États :
  turquoise #2DD4BF, ambre #F5B454, rose #F47185, info = pervenche clair #8FA6FF.
- Graphiques du tableau de bord : la donnée en `accent` (noir en clair, pervenche en sombre).
- Thème CLAIR inchangé pour l'instant (MEDMEDBEN valide d'abord le sombre).
- Preuves : analyze 0, 551 tests ; captures accueil, Vente, Achats en sombre vérifiées.

### Accueil : bande « Aujourd'hui » — 2026-10-28 (MEDMEDBEN, Claude)

- `_Today` dans `desktop_shell.dart`, avant les tuiles : petites cartes cliquables, une ligne (3 par ligne
  sous 1180 px) — Caisse, Messages non lus, Tâches, Alerte la plus grave, + Ventes du jour et À traiter
  (transferts / livraisons). Données : `dashboardSummaryProvider` + `conversationsProvider(false)` ; un bloc
  non envoyé par le serveur (droits) n'est pas affiché.
- Preuves : analyze 0, 551 tests ; capture accueil vérifiée.

### Poste : accueil à tuiles au lieu du menu latéral — 2026-10-28 (MEDMEDBEN, Claude)

- `ui/desktop/desktop_shell.dart` réécrit : plus de sidebar. À la connexion, ÉCRAN D'ACCUEIL (compte + toutes
  les fonctionnalités en tuiles, 3 par ligne, 2 sous 1180 px) ; « L'essentiel » en grand (Tableau de bord et
  Vente pleins, puis Stock, Catalogue, Transferts, Achats), le reste en tuiles moyennes avec une ligne d'aide.
  Dans une fonctionnalité : barre du haut avec bouton « Accueil » à gauche (Alt+Origine), puis le titre.
- L'ancien « Accueil » (chiffres du jour) s'affiche « Tableau de bord » ; `destinationsFor` et les droits sont
  inchangés ; `goToDestination` / assistant suivent toujours. Mobile inchangé (onglets en bas).
- `SidebarCollapsedController` et son test retirés (plus de menu à réduire) ; `shell_test.dart` adapté.
- Preuves : analyze 0, 551 tests ; captures accueil (clair + sombre) et Stock vérifiées.

### Thème sombre noir (opposé du clair) — 2026-10-27 (MEDMEDBEN, Claude)

- Palettes `desktopDark`/`mobileDark` : noir zinc (#09090B fond, cartes #111113, filets #27272A), texte
  blanc, action principale BLANCHE texte noir ; aucun bleu (l'état « info » passe en gris clair). Les états
  ok/warn/error gardent leur couleur. UI seulement.
- Preuves : analyze 0, 556 tests ; captures Accueil, Vente, Achats en sombre vérifiées.

### Ordre actions → recherche → filtres + Planning jamais vide — 2026-10-26 (MEDMEDBEN, Claude)

- Règle d'écran : les ACTIONS en haut, puis la recherche, puis les FILTRES juste au-dessus de la liste.
  Appliqué à Stock, Achats, Transferts (filtres déplacés), Signalements et Réappro (action séparée des filtres).
  Inventaire était déjà conforme ; Catalogue garde « Nouveau produit » à côté de sa recherche.
- Planning : guide en 3 étapes, action « Nouvelle tâche », filtres, en-tête de tableau, lignes avec icône du
  type ; vide → tableau d'EXEMPLES grisés (maquette) au lieu d'une page blanche. Logique inchangée.
- Preuves : analyze 0, 556 tests ; captures Planning, Stock, Achats vérifiées.

### Boutons d'action compacts + caisse resserrée — 2026-10-26 (MEDMEDBEN, Claude)

- `ActionTile`/`ActionGrid` (Stock, Achats, Transferts…) : petits boutons 32 px à la suite ; l'explication
  passe en infobulle ; l'action principale est pleine, les autres bordées.
- Vente : ligne du panier sur UNE bande (~50 px : nom + prix, quantité, total, gestes en icônes 26 px),
  ticket/caisse/acheteur/total resserrés, boutons d'action 32 px, bouton principal 42 px. ~6 lignes visibles.
- Preuves : analyze 0, 556 tests ; captures Vente et Stock vérifiées.

### Refonte UI « shadcn » (thème clair) — 2026-10-26 (MEDMEDBEN, Claude)

Front seulement, aucune logique touchée. Maquette fournie (Shadcn UI Kit, CRM Dashboard).
- Thème clair : palette zinc neutre (fond #FAFAFA, cartes blanches à filet #E4E4E7, noir #18181B) ;
  cartes 12 px, champs et boutons 8 px (plus de pilules) ; titres moins gras. Couleur réservée aux états.
- Composants partagés : `StatTile`/`ActionTile` neutres (choisi/principal = plein noir), `PillTabs` en onglets
  gris doux, menu latéral à plat (actif en gris), barre du haut 52 px. `StatusTone.gradient()` retiré.
- Accueil : disposition de la maquette — en-tête (titre + actions), rangée de KPI neutres (verdict du jour en
  tête), 3 panneaux (état du stock / à faire maintenant / meilleurs produits), courbe des ventes, tableau
  « À réapprovisionner ». Graphiques en noir et gris.
- Vente : plus d'espace, tuiles d'articles plus petites (nom, point de stock, prix), total et boutons sans
  halo ni dégradé, caisse et acheteur en cartes sobres.
- Sombre : suit les mêmes formes ; ses couleurs sont à retravailler (prochaine demande de MEDMEDBEN).
- Preuves : analyze 0, 556 tests ; captures Accueil (clair + sombre), Vente, Stock vérifiées.

### Couleurs vives et cohérentes dans toute l'app — 2026-10-14 (MEDMEDBEN, Claude)

- Accueil : tuiles et bandeau du jour en DÉGRADÉS vifs pleins, texte blanc (`_gradients` dans
  `home_screen.dart`) : cyan→émeraude (bon), indigo→bleu (en cours), ambre→orange (à surveiller),
  rose→magenta (urgent).
- Toutes les pages : couleurs d'état du thème (`ok`/`warn`/`error`/`info` + fonds) passées sur la même famille,
  en clair et en sombre ; `StatusTone.gradient()` ajouté ; l'action principale (`ActionTile.prominent`) et le
  filtre choisi (`StatTile.selected`) en dégradé plein, texte blanc.
- Preuves : app analyze 0, 555 tests ; captures Stock (clair) et Transferts (sombre) vérifiées.

### Thème clair monochrome (maquette MEDMEDBEN) — 2026-10-13 (MEDMEDBEN, Claude)

- Palette claire (desktop + mobile) : fond gris perle #E9E9EC, cartes et menu BLANCS, accent NOIR #111113
  (boutons, pastilles actives), couleurs gardées pour les états (vert, ambre, rouge, bleu). Remplace « ardoise ».
- Formes du clair (`app_theme.dart`, si `!dark`) : cartes 20 px, champs 14 px, boutons en pilule.
- Menu (desktop, clair) : carte blanche flottante arrondie (`_Floating`), élément actif en pilule noire.
- Accueil (clair) : tuiles « travail en cours » en carte noire pleine, texte blanc.
- Sombre inchangé. Captures 50-53 (`clair`) ajoutées à `screen_captures_test.dart`.
- Preuves : app analyze 0, tests verts ; captures Accueil, Vente, Stock, Transferts en clair vérifiées.

### Tickets en rouleau bloqués « en erreur » — 2026-10-13 (MEDMEDBEN, Claude)

- Terrain : la tâche d'un ticket (rouleau) restait en ERREUR dans la file Windows, les autres formats passaient.
  Cause : format de papier SUR MESURE (80 × hauteur exacte) refusé par des pilotes thermiques.
- Correctif : pour un ticket (largeur 80/58 mm), on n'impose plus de papier — web : `@page{margin:0}` sans
  `size` (image à la largeur exacte) ; poste : `usePrinterSettings: true` (papier du pilote, réglé sur le
  rouleau). Documents A4/A5 et étiquettes : format exact inchangé.
- Preuves : app analyze 0, 555 tests ; impression réelle à constater sur le poste.

### Menu, filtres compacts, thème clair, Transferts, Messages, Fournisseurs, dates des Rapports — 2026-10-13 (MEDMEDBEN, Claude)

- Menu caché : la MÊME double flèche (chevronsRight) que pour réduire, en haut à gauche de la barre de titre
  (`_TopBar.onExpand`) ; la languette du bord est supprimée.
- Filtres trop grands : `StatTile` devient une pastille compacte d'une ligne (rangée `Wrap`) ; `chipTheme`
  global compact (toutes les `ChoiceChip`/`FilterChip` de l'app).
- Thème clair « ardoise » (choix MEDMEDBEN parmi 4 palettes, 2026-10-13 ; remplace le « papier » du même
  jour, refusé) : fond #D5DBE3, cartes gris perle #EEF1F5, bordures #B9C2CE, texte bleu nuit, accent #1A5FB4.
- Transferts : circuit en 4 étapes, pastilles-filtres (À traiter, En préparation, En route, Reçus, Avec écart,
  Refusés/annulés), cartes avec produits, frise Demandé → Préparé → Expédié → Reçu, bouton de la prochaine
  étape selon le compte (`_nextStep` → `_perform`).
- Messages : rangée « Équipe » (avatars) — toucher un membre ouvre sa discussion privée ou en crée une ;
  liste façon messagerie (avatar, nom, sujet, heure, pastille de non-lus) ; fil en bulles avec avatar,
  séparateurs de jour, heure dans la bulle.
- Fournisseurs : présentés comme les confrères (bandeau de totaux + cartes contact : Commander, Je le paie,
  Fiche).
- Rapports : « On me réclame » accepte une période du … au … (`GET /reports/product-demand?from&to`, jours
  d'Alger inclus, remplace `days`) ; « Ne part plus » : « Depuis le … » au calendrier.
- Preuves : backend tsc + eslint OK, e2e product-reports 24/24 ; app analyze 0, **555 tests** ; captures
  Stock, Transferts, Fournisseurs, Utilisateurs (clair), Catalogue mobile (clair) vérifiées.

### Stock sans achat + Achats, Historique, Activité lisibles — 2026-10-13 (MEDMEDBEN, Claude)

- Stock initial à la création d'un produit : existait déjà (Catalogue → nouveau produit, champs magasin /
  dépôt, à l'auteur) ; texte d'aide complété.
- NOUVEAU : **entrée de stock manuelle** pour un produit existant, sans achat. Migration additive
  `20261013090000_stock_manual_entry` (`StockMovementType.ENTREE_MANUELLE`). `POST /stock/entries`
  (ADMIN|MAGASINIER + `stock.adjust`, `@RequireFreshAccess`) : quantité > 0, motif obligatoire (≥ 3), magasin
  ou dépôt, idempotente par `id` client, mouvement au journal (userId) + audit. Le journal
  (`GET /stock/movements`) porte désormais `userName` (« par … »), masqué au vendeur pour une perte.
  App : `LossForm.entry` (même formulaire), bouton vert « Ajouter du stock » (écran Stock et fiche produit),
  journal du produit avec auteur et motif.
- Achats : guide 4 étapes, actions (Nouvelle commande, Que racheter ?, Fournisseurs, Stock sans achat),
  tuiles-filtres (Brouillons, À recevoir, Partiellement reçues, En retard, Terminées), cartes avec
  prochaine étape et bouton « Réceptionner » direct ; menu d'une commande avec icônes colorées.
- Historique (audit) : bandeau d'explication, filtres d'action en pastilles colorées, lignes rangées par
  jour, icône colorée et aperçu du changement principal sans ouvrir la fiche.
- Activité (rapports) : bandeau d'explication, cartes avec icône + rôle, chiffres en pavés colorés (marge
  verte/rouge, ruptures rouges → Stock), barres par catégorie et par fournisseur (part reçue).
- Preuves : backend tsc + eslint OK, e2e stock 20/20, unitaires stock 2/2 ; app analyze 0, **554 tests** ;
  captures Achats, Historique, Stock vérifiées.
- **Prochaine étape** : même traitement pour Transferts, Réappro, Tâches, Signalements, Devis ; libellés
  lisibles des champs bruts de l'historique (`adjustedLines`, statuts `VALIDEE`…).

### UI/UX Stock, Inventaire, Vente + droits du magasinier — 2026-10-13 (MEDMEDBEN, Claude)

- Demande : pages Stock et Inventaire jamais « vides sans sens », actions en boutons clairs, couleur qui
  indique, et rendre au rôle principal ce qui était réservé à l'admin.
- `ui/widgets/page_kit.dart` (NOUVEAU, à réutiliser sur les autres écrans) : `StatTile`/`StatGrid` (chiffre clé
  coloré qui filtre), `ActionTile`/`ActionGrid` (action expliquée), `GuideSteps` (« comment ça marche »).
  Code couleur : rouge = à traiter, ambre = à surveiller, vert = en ordre, bleu = en cours / info.
- Stock : tuiles Produits / Rupture / Faible / En stock (filtres), actions Déclarer une perte · Compter ·
  Transférer · À racheter · Réceptionner (selon le menu du compte), liste triée rupture d'abord, bordure
  colorée ; fiche produit avec état, seuil et « Déclarer une perte sur ce produit » ; onglet Pertes avec
  compteur et guide ; « Valider » en vert. Guide en 3 étapes si le catalogue est vide.
- Inventaire : déroulé en 4 étapes toujours visible (étape courante en surbrillance), « Reprendre INV-… »,
  « Comptage tournant » / « Inventaire complet » (type présélectionné), alerte admin « N à valider »,
  tuiles-filtres, cartes colorées avec barre d'avancement.
- Vente : Remise (ambre) · Devis (bleu) · Vider (rouge) en boutons étiquetés au-dessus d'Encaisser, poste
  ET téléphone ; remise appliquée en pastille retirable.
- Droits : MAGASINIER + `supplier.write` (créer/modifier un fournisseur) ; reprise de dette et suppression
  restent ADMIN (403 serveur, champ masqué dans l'app). Seuil minimum : déjà ouvert (doc corrigée).
- Preuves : backend tsc + eslint OK, e2e suppliers 16/16 ; app analyze 0, **552 tests** ; captures 18, 19,
  21, 22, 36, 37 vérifiées.
- **Prochaine étape** : appliquer `page_kit` aux autres écrans (Transferts, Achats, Réappro, Tâches,
  Signalements…) — même logique : chiffres clés, actions claires, guide quand c'est vide.

### Impression au bon format (desktop et web) — 2026-10-12 (MEDMEDBEN, Claude)

- Cause des tickets sur A4 au poste : `Printing.layoutPdf` sans `format` → le plugin Windows règle le papier de
  l'imprimante en A4 par défaut. Désormais `core/pdf_printing.dart` lit le format du PDF (MediaBox) et le passe
  (`dynamicLayout: false`) : Windows règle le papier à la taille exacte (ticket 80/58 mm, étiquette, A5/A4).
- Poste de bureau : « Mon profil → Imprimantes de ce poste » — une imprimante par sorte de papier (tickets,
  étiquettes, documents ; sorte déduite du format : largeur 80/58 mm = ticket). Choisie : impression DIRECTE
  (`directPrintPdf`), sans dialogue. Réglage local au poste.
- Web (retours terrain des 12-13/10 : toujours A4, puis l'ordre ne part pas et il faut rafraîchir) : le plugin
  ignore `format` dans le navigateur, et son pdf.js (CDN unpkg + `eval`) est REFUSÉ par la CSP de
  `web.nginx.conf` — son verrou interne restait pris → plus aucune impression avant rechargement. Désormais
  pdf.js 5.7.284 est servi par le site (`app/web/pdfjs/`, Apache-2.0, sans eval) et `web/pdf_print.js`
  (`printPdfAtSize`, appelé par `core/web_print_web.dart`) dessine les pages (203 dpi) dans une iframe HTML
  `@page { size: L×H mm; margin: 0 }`. Vérifié sous la CSP de prod (Chrome headless) : ticket 58 → page
  58 × 83,6 mm, facture → A4, 2e impression sans rechargement, aucune violation CSP.
- Photo web « Could not load Blob » : la CSP n'autorisait pas `blob:` dans `connect-src` (le sélecteur relit la
  photo par une URL blob:) → ajouté. nginx : `.mjs` servi en `text/javascript` (nosniff).
- Preuves : app analyze 0, **551 tests** (test `pdf_printing_test.dart`). Impression réelle à constater sur le poste.

### Photo produit sur le web — 2026-10-12 (MEDMEDBEN, Claude)

- Cause trouvée (message terrain « Could not load Blob from its URL. Has it been revoked? ») : dans le
  NAVIGATEUR, `image_picker` redimensionne via une image temporaire (blob) révoquée avant la lecture. Correctif
  (`core/photos.dart`) : pas de redimensionnement demandé au sélecteur sur le web — `compressPhoto` réduit déjà la
  photo (≤ 1024 px). Téléphone et Windows inchangés.
- Preuves : app analyze 0, tests catalogue/signalements OK, `flutter build web` OK. Non reproduit en vrai
  navigateur ici (sélecteur de fichier non automatisable) : à constater sur le VPS.

### Impression : formats, bons industriels, étiquettes lisibles, remise en % — 2026-10-12 (MEDMEDBEN, Claude)

- **Paramètres → Impression** (migration additive `20261012120000_store_print_settings`) : ticket (rouleau 80 mm,
  58 mm, A5, A4), documents (A4, A5), étiquette en rouleau (largeur × hauteur en mm, 20-150), e-mail et pied de page
  du magasin. Facture/avoir à identité FIGÉE : le format, lui, est celui du jour (`withCurrentPrint`).
- **Bon industriel unique** `common/pdf/business-document.ts` : en-tête magasin (NIF, RC, NIS, AI), cartouche noir
  (titre, N°, date, références), encadrés des parties, tableau quadrillé et numéroté (en-tête répété), totaux
  encadrés, « Arrêté … à la somme de » en toutes lettres (`amount-in-words.ts`, testé), cases de signature, pied
  « Page x / n ». Utilisé par facture, bon de vente (ticket A5/A4), devis, bon de commande, avoir/bon de retour,
  retour fournisseur et **bordereau de transfert** (sans prix, 3 signatures).
- **Ticket** 80 ou 58 mm, hauteur EXACTE (deux passes : plus de papier perdu), pied de page du magasin.
- **Étiquettes** : barres seules étirées sur toute la largeur (zones de silence), code en clair DESSOUS, plus gros
  et espacé (avant : chiffres collés et petits) ; mise en page proportionnelle (ex. 35 × 45 et 45 × 35 mm vérifiés).
- **Remise en DA ou en %** (ligne et facture) : `ui/widgets/discount_dialog.dart`, aperçu du net, « Appliquer »
  grisé sous le prix d'achat, montant relu au clic.
- Outil : `backend/test/tools/print-samples.ts <dossier>` écrit des PDF d'exemple (relecture visuelle).
- Preuves : backend tsc/lint OK, **188 unitaires**, **177 e2e** (documents, paramètres, étiquettes, ventes, devis,
  achats, retours, transferts) ; app analyze 0, **550 tests** ; rendus PDF vérifiés à l'image (facture A4, bon de
  vente A5, bordereau A5, ticket 58 mm, étiquettes 35×45, 45×35, A4).

### Vente v4 : acheteur obligatoire, remise facture, profit, mise en page — 2026-10-12 (MEDMEDBEN, Claude)

- **Serveur** (migration additive `20261012090000_sale_discount_cost`) : `Sale.discountAmount` (remise sur toute
  la facture, admin ET vendeur, répartie sur les lignes au prorata de leur marge, jamais sous le coût) ;
  `SaleLine.costHt` (coût FIGÉ à la vente) ; `SaleDto.profitHt`. Vente à un fournisseur :
  `GET /confreres/suppliers`, `POST /confreres/suppliers/:id/customer` (fiche client liée, comme un confrère).
  Renvoi idempotent : la remise répartie est comparée à la remise globale.
- **App** : acheteur OBLIGATOIRE à chaque vente (`buyer_picker.dart` : Passager / Client / Confrère /
  Fournisseur, liste + recherche) — Encaisser et F9 demandent d'abord l'acheteur ; quantité saisie au clavier
  (toucher la quantité) ; « Remise sur la facture » (max affiché) ; profit estimé dans le ticket, profit
  serveur dans l'historique (tuile, détail, bandeau) — admin et vendeur.
- **Mise en page** : ticket collé à droite sur toute la hauteur (38 %, 440-620 px), marges réduites, tuiles
  plus grandes avec photo, onglets plus grands ; en-tête 44 px (poste) / 48 px (téléphone) ; menu latéral
  réduit = CACHÉ, poignée « › » au milieu du bord gauche pour le rouvrir.
- **Photo produit** : toute erreur de choix est dite ; si l'envoi de la photo échoue, le produit reste
  enregistré et un message dit que seule la photo manque (avant : un nouvel essai le recréait) ; vignette
  « photo indisponible » si elle ne se charge pas. Cause du bug terrain NON reproduite : à re-tester.
- **e2e enfin lancés** (Docker relancé) : **670 tests passent** — dont confrères, caisse du jour, magasinier,
  remise/profit/fournisseur. Corrigé : `users-audit` avait l'assertion « token d'un compte supprimé » dans le
  test de réinitialisation (déplacée ; réinitialisation → 401, suppression → refusé).
- Preuves : backend tsc/lint OK, 166 unitaires, **670 e2e** ; app analyze 0, **549 tests** ; `flutter build web`
  OK ; captures 07, 21, 22 vérifiées. Build Windows non vérifiable sur ce PC (`atlstr.h` manquant).

### Hors ligne : tarifs mémorisés ; magasinier crée les produits — 2026-10-12 (MEDMEDBEN, Claude)

- **Vente hors ligne** : les tarifs n'étaient lus qu'en ligne → hors ligne, aucun tarif par défaut, tout
  produit « sans prix » et Encaisser bloqué. Désormais `loadPriceTiers` les mémorise (réglages locaux) à
  chaque connexion (avec la synchro du catalogue) et à chaque lecture ; hors ligne, la mémoire est rendue.
  Test `price_tiers_offline_test.dart`.
- **Décision MEDMEDBEN du 2026-10-11** : le MAGASINIER crée et modifie les produits, prix compris
  (`product.write` + `price.manage` ajoutés au rôle ; routes produit, photo et prix ouvertes à MAGASINIER).
  Restent ADMIN : désactiver (`product.disable`), catégories, tarifs (Paramètres), imports. Vendeur inchangé.
  App : `CatalogRights` (catégories → `canManageCategories`, ADMIN). `docs/permissions.md` à jour.
- Preuves : backend tsc/lint OK, 166 unitaires ; app analyze 0, **548 tests**.
  ⚠️ e2e NON lancés (données Docker de ce PC supprimées pour libérer le disque, à la demande de MEDMEDBEN) :
  `catalog.e2e-spec.ts` mis à jour (magasinier crée/modifie/photo/prix, ne désactive pas ; vendeur 403).

### Vente : ticket aéré — 2026-10-09 (MEDMEDBEN, Claude)

- Le ticket ne montrait qu'un produit : caisse en UNE ligne (détail en infobulle), client sur une ligne
  fine, total sur une ligne, Encaisser 52 px, devis / vider discrets (téléphone : icônes à côté
  d'Encaisser), lignes du ticket resserrées, panneau plus large sur grand écran (420 → 520 px).
- Preuves : app analyze 0, **546 tests** ; captures 21/22 vérifiées (3 produits visibles sur téléphone).

### Vente : rupture au magasin — 2026-10-09 (MEDMEDBEN, Claude)

- Ajout d'un produit sans stock au MAGASIN (tuile, recherche, douchette) : fenêtre « en rupture au
  magasin » avec stock magasin + dépôt ; « Ne pas l'ajouter » / « L'ajouter quand même » (s'il est ramené
  du dépôt). Ticket qui dépasse le stock du magasin : alerte qui nomme les produits et **Encaisser bloqué**
  (F9 aussi) — le serveur refuserait (règle 9). Devis toujours possible. Produit « commande autorisée »
  (backorder) : aucun blocage, comme au serveur. Stock inconnu (hors ligne / sans droit) : rien n'est
  bloqué côté app, le serveur juge à la synchronisation. Stock relu après chaque vente.
- Preuves : app analyze 0, **546 tests** (test « rupture au magasin » ajouté) ; capture 21d vérifiée.

### Catalogue modernisé — 2026-10-09 (MEDMEDBEN, Claude)

- Onglets en pastilles (`ui/widgets/pill_tabs.dart`, partagé avec la Vente). Catégories en pastilles sur UNE
  ligne qui défile (« Toutes » + l'arbre), « Inclure les inactifs » au bout.
- Bandeau cliquable : produits / en stock (vert) / stock faible (orange) / en rupture (rouge) — toucher un
  état filtre la liste, le retoucher le retire (stock lu en ligne ; sans droit ni réseau, pas de bandeau).
- Tableau poste : colonne Produit (photo, nom, réf · marque), catégorie en pastille, prix de vente mis en
  avant, stock + seuil ; **débordement corrigé** (colonne des 3 boutons trop étroite). Téléphone : prix de
  vente en couleur, photo plus grande, réf · marque.
- Preuves : app analyze 0, **545 tests** (2 tests adaptés : pastilles au lieu du menu, colonne « Produit ») ;
  captures 12/14 vérifiées.

### Accueil : code couleur explicite — 2026-10-09 (MEDMEDBEN, Claude)

- Code couleur UNIQUE, rappelé par une légende : vert = bon / argent qui rentre, bleu = en cours, orange = à
  surveiller, rouge = urgent. Chaque carte prend la couleur de SON état (ex. tâches rouges s'il y a du retard,
  stock rouge si rupture, orange si sous le seuil, vert sinon).
- Verdict du jour en tête (« Tout est en ordre » / « N points à surveiller » / « N urgences »), « À faire
  maintenant » (du plus grave au moins grave, cliquable vers l'écran où agir ; téléphone : 3 puis « Voir les
  autres » ; poste ≥ 1200 px : colonne de droite). Trois blocs titrés : Ventes du jour (tendance vs hier),
  Travail en cours, Dettes (part en retard en barre). Courbe et meilleurs produits en vert (CA). À
  réapprovisionner : rouge épuisé, orange sous le seuil. Aucune donnée nouvelle, aucun droit changé.
- Preuves : app analyze 0, **545 tests** ; captures 45/46 vérifiées.

### Vente v3 : Clients, Confrères, Historique en cartes — 2026-10-09 (MEDMEDBEN, Claude)

- `contact_card.dart` (partagé) : carte contact (avatar à initiales teinté par l'état, téléphone, étiquettes,
  statut en couleur, montants, jauge de crédit utilisé, gestes) + grille adaptative + bandeau de chiffres.
- Clients : cartes (Vendre → panier avec ce client, Encaisser si dette, Fiche), bandeau (clients, avec dette,
  total dû, en retard). Téléphone : « Nouveau client » en bouton icône (la recherche garde la place).
  Choix du client à la caisse : initiales + dette en couleur.
- Confrères : mêmes cartes (il me doit / je lui dois, net en couleur), bandeau des totaux.
- Historique : ventes groupées par jour (AUJOURD'HUI, HIER, date), mini-tickets (Ticket/Facture, payée /
  reste / annulée barrée), bandeau (ventes, CA, reste à encaisser).
- Preuves : app analyze 0, **545 tests** ; captures 23, 23b, 23c, 23d vérifiées. À valider par MEDMEDBEN.

### Vente v2 : couleurs utiles, encaissement façon caisse — 2026-10-09 (MEDMEDBEN, Claude)

- Tuiles : couleur = état du stock AU MAGASIN (vert en stock, orange ≤ seuil, rouge rupture) + quantité,
  légende ; hors ligne, pas de couleur (jamais un stock inventé). Filtres par catégorie au-dessus de la grille.
- Encaissement (`payment_dialog.dart`) : total en afficheur, montants rapides (compte juste, arrondis
  100/500/1 000/5 000, billets), résultat en direct (vert monnaie, orange reste à crédit, rouge il manque —
  vente comptoir non soldée : bouton grisé). Poste : F2 recherche, F9 encaisser. Client : zone dédiée.
- **À valider par MEDMEDBEN** avant d'attaquer le reste de l'app (sa demande : on finit la Vente d'abord).
- Preuves : app analyze 0, **545 tests** ; captures 21, 21c (encaissement), 22 vérifiées.

### Caisse du jour + refonte visuelle de la Vente — 2026-10-08 (MEDMEDBEN, Claude)

- **Une caisse ne vit qu'un jour** (heure d'Alger, décision MEDMEDBEN) : une caisse d'un jour passé n'accepte
  plus ni vente espèces ni mouvement (`lockOpenSession`) ; elle est **clôturée automatiquement** (attendu
  calculé, compté et écart VIDES, note « Clôture automatique… », audit VALIDATE) dès que `GET
  /cash-sessions/current`, la liste admin ou une ouverture passe. Le caissier rouvre avec le fond du jour.
  App : `todaysCash()` traite aussi une caisse mémorisée d'hier (hors ligne) comme fermée ; rapport Z et liste
  admin affichent « non comptée » / « Clôture auto » (jamais un faux 0).
  ⚠️ Limite connue : une vente espèces faite hors ligne la veille et synchronisée après minuit est refusée
  (caisse close) — comme après une clôture manuelle.
- **Refonte visuelle Vente** (sans changer les règles) : onglets en pastilles (dégradé d'accent, passent à la
  ligne sur téléphone — le 4ᵉ onglet « Confrères » écrasait le sélecteur), carte « tiroir » (ouverte : montant,
  heure, fond, mouvements, clôturer ; fermée : « Ouvrir la caisse » + consigne), afficheur total lumineux,
  bouton Encaisser en dégradé vert→turquoise (caisse fermée : « Ouvrir la caisse pour encaisser »), tuiles
  avec liseré couleur par catégorie et prix en pastille, ticket daté avec pointillés. Couleurs du thème AMPÈRE.
- Preuves : backend tsc/lint OK, 166 unitaires ; app analyze 0, **545 tests** ; captures 21/22 vérifiées.
  ⚠️ e2e NON lancés (Docker arrêté) : `cash-sessions.e2e-spec.ts` (test « caisse de la veille » ajouté).

### Confrères — 2026-10-08 (MEDMEDBEN, Claude)

- Décisions MEDMEDBEN : admin + vendeur (magasinier exclu), depuis l'écran Vente ; dette SANS plafond des deux
  côtés ; le versement AU confrère = paiement fournisseur, admin seul.
- Modèle : un confrère = un `Customer` relié à sa fiche `Supplier` (`Customer.supplierId`, unique). Migration
  **additive** `20261008090000_customer_confrere`.
- Serveur (`src/confreres/`) : `GET /confreres` (soldes : il me doit / je lui dois / net), `POST /confreres`
  (crée client + fournisseur), `POST /confreres/:id/deals` = achat (`receive`) ou échange (`receive` + `give`)
  en UNE transaction : réception hors commande au magasin (exception `confrere` dans
  `ReceptionsService.createInTx`) + vente à crédit. Idempotent (2 clés : `clientMutationId`, `saleMutationId`).
  Vente à un confrère (panier, hors ligne compris) : ni plafond ni échéance obligatoire.
- App : segment « Confrères » dans Vente (Lui vendre → panier, Lui acheter, Échange, Il me paie, Je le paie
  [admin]). Achat/échange EN LIGNE seulement. `SupplierPaymentDialog` rendu réutilisable.
- **Audit sécurité** (2026-10-08) : corrigés — un vendeur ne peut plus faire baisser le coût (plancher de vente)
  par un achat à un confrère (422) ; fournisseur lié désactivé = plus de crédit illimité ; création du fournisseur
  auditée. Exception vendeur documentée dans `docs/permissions.md` (section Confrères). Non corrigés (mineurs) :
  rejeu d'un échange renvoyé sans `give` répond `saleNumber: null` ; pas de seuil de montant sur l'achat vendeur
  (audité + notifié à l'admin).
- Assistant : « 9aleb » / « qaleb » remplacés par « hawes ».
- Preuves : backend tsc/lint OK, **166 unitaires** ; app analyze 0, **544 tests**.
  ⚠️ **e2e NON lancés** (Docker arrêté) : `confreres.e2e-spec.ts` (8 tests), `money-contract` (route ajoutée) et
  la migration — `npm run test:e2e -- --runInBand confreres money-contract`.

### Supprimer un utilisateur — 2026-10-07 (MEDMEDBEN, Claude)

- `DELETE /users/:id` (ADMIN, `user.manage`, droits relus) : le compte est ARCHIVÉ (règle 7, l'historique le
  désigne) — `deletedAt` posé, inactif, rôles retirés, sessions révoquées, email/téléphone libérés, absent de
  `GET /users`. Plus de réactivation ni de mot de passe (409) : on recrée un compte. Jamais soi-même (403),
  jamais le dernier admin actif (409). Audit `CANCEL` (opération DELETE) avec l'état d'avant.
- Migration **additive** `20261007090000_user_deleted_at` (colonne `User.deletedAt`, appliquée au démarrage
  du backend).
- App : « Supprimer » (rouge) dans le menu d'un compte, confirmation Danger.
- **Audit sécurité** (2026-10-07) : 0 bloquant. Corrigés : la confirmation dit de synchroniser d'abord ses
  appareils (sa file hors ligne ne pourra plus partir) ; `update`/`resetPassword` toujours sous le verrou des
  comptes (course qui rendait son email à un compte supprimé) ; e2e « son token encore valide n'écrit plus
  rien (POST /sync → 403) ».
- Preuves : backend tsc/lint OK, **166 unitaires** ; app analyze 0, **543 tests**.
  ⚠️ **e2e NON lancés** (disque du PC plein, Docker arrêté) : `users-audit.e2e-spec.ts` (2 tests ajoutés) et la
  migration sont à passer — `npm run test:e2e -- --runInBand users-audit` dès que Docker tourne.

### Version web (iPhone / navigateur) — 2026-10-06 (MEDMEDBEN, Claude)

- Même code, cible web ajoutée (`app/web/`) ; aucun écran réécrit. Adaptations : base locale par cible
  (`data/local/database_opener*.dart` : fichier SQLite / SQLite WebAssembly en IndexedDB), exports par cible
  (`core/file_save*.dart` : disque / téléchargement).
- Hébergement : `app/Dockerfile.web` (Flutter 3.44.8 exact — l'image 3.44.0 aurait un Dart trop ancien — + nginx), service `web` dans
  `infra/docker-compose.yml`, Traefik : `/api` → backend, le reste → web. Voir `docs/DEPLOYMENT.md`.
- Preuves : app analyze 0, **542 tests** ; `flutter build web` OK ; Chrome sans écran : écran de connexion
  sans erreur ; base de l'app ouverte dans le navigateur et CONSERVÉE après rechargement (IndexedDB).
- **Audits** (2026-10-06) : 0 bloquant. Corrigés : CSP stricte + Permissions-Policy + `server_tokens off`
  (nginx), HSTS (Traefik), scanner caméra retiré du web (script d'un CDN tiers), téléchargement différé
  (Safari), gzip, 404 pour un fichier manquant, `pub get --enforce-lockfile`, `.dockerignore` sans secrets,
  `API_DOMAIN` obligatoire. **Vérifié sous la CSP** dans Chrome : app affichée, aucune violation, base OK.
- **Mis en ligne** sur le VPS (fix : `build_runner` dans l'image, les modèles générés sont hors Git).
- **Scanner caméra réactivé sur le web** (demande MEDMEDBEN) : zxing-wasm hébergé dans `web/zxing/` au lieu du
  CDN ; vérifié sous la CSP dans Chrome : EAN-13 décodé (`2000000000015`), aucune requête vers le CDN.
- Non prouvé ici (disque du PC plein, Docker figé) : build de l'image `web` et connexion bout en bout →
  à constater au premier `docker compose up -d --build web` sur le VPS.
- Ce PC : build Windows en échec `atlstr.h` manquant → réinstaller « C++ ATL » (Visual Studio Installer).

### Vente en mode caisse — 2026-10-06 (MEDMEDBEN, Claude)

- **Grand écran** : à gauche recherche/douchette + catalogue en TUILES (nom, réf., prix, pastille « déjà au
  panier ») ; à droite le TICKET : caisse (ouvrir / mouvements / clôturer, déplacée de l'en-tête), client,
  lignes (nom + montant, − qté +, prix / remise / retirer), afficheur « TOTAL À PAYER », gros bouton vert
  Encaisser, Devis / Vider. « Entrée » : code-barres exact, sinon le produit UNIQUE trouvé.
- **Téléphone** : recherche + ticket en liste, barre de paiement fixe en bas (total sur une ligne, Encaisser).
- Ajouter un produit efface le message précédent (il masquait le bouton Encaisser).
- Audit sécurité : rien à signaler (droits inchangés, serveur inchangé). Reviewer bloqué (délai) : points
  vérifiés à la main (code mort retiré, droits caisse, règle Entrée).
- Preuves : app analyze 0, **542 tests** ; captures 21 (desktop) et 22 (mobile) vérifiées.
- Limite connue : la tuile montre le prix au tarif par défaut ; la ligne applique celui du client choisi.

### Inventaire simplifié — 2026-10-06 (MEDMEDBEN, Claude)

- **Moins d'étapes** : « Nouvel inventaire » (lieu présélectionné, « Tout le lieu » par défaut) → la saisie
  s'ouvre AUSSITÔT. Toucher un inventaire en cours = la saisie. Saisie : une ligne par produit (nom, case
  « Compté »), recherche, compteur « x sur y comptés », deux boutons (Enregistrer / Terminer). L'admin a
  « Terminer et ajuster » (confirmation puis ajustement). Terminé → fiche : écarts d'abord, Modifier / Ajuster
  le stock / Supprimer.
- **Modifier** : en cours = compteur ; terminé non ajusté = ADMIN seul (reste terminé, date de clôture
  d'origine). **Supprimer** (`DELETE /inventories/:id`, droits relus) : en cours = ADMIN|MAGASINIER ; terminé =
  ADMIN ; ajusté = jamais (409). État gardé à l'audit (CANCEL), alertes de l'inventaire retirées.
- **Audits** (2026-10-06), corrigés avec contre-preuves e2e : le magasinier pouvait rouvrir un terminé puis le
  supprimer (écarts effacés) → 403 ; une ligne renvoyée inchangée relisait son théorique (une vente survenue
  depuis faussait l'ajustement) → ligne inchangée ignorée ; garde de double correction depuis le LANCEMENT.
- Preuves : backend lint/tsc OK, 166 unitaires, **655 e2e** ; app analyze 0, **541 tests** ; captures 36-38
  vérifiées.
- **Prochaine étape** : rebuild des apps et redéploiement du backend.

### Fiche contact + suppression — 2026-10-06 (MEDMEDBEN, Claude)

- **Fiche contact** (`ui/widgets/contact_profile.dart`) pour clients ET fournisseurs : initiales, coordonnées
  copiables, chiffres du compte, actions, bouton **Supprimer**.
- **Supprimer = désactiver** (`isActive:false`, règle 7 : ventes/achats/règlements gardés). ADMIN seul.
  Refusé (409) tant que la dette client / le reste à payer fournisseur n'est pas à 0 (ni avoir/trop-payé),
  et pour un fournisseur tant qu'une commande est en cours. Pas de réactivation dans l'app (les inactifs ne sont
  listés nulle part) : à ajouter si le terrain le demande.
- **Audits** (2026-10-06) : 0 bloquant. Corrigés : interrupteur « Client actif » réservé à l'admin (le vendeur
  aurait pris un 403, test) ; verrou `Supplier FOR UPDATE` dans réception et commande (course avec la
  suppression) ; refus si commande en cours (e2e) ; doc OpenAPI de `isActive`.
- Preuves : backend lint/tsc OK, 166 unitaires, **654 e2e** ; app analyze 0, **539 tests**.
- **Prochaine étape** : rebuild des apps et redéploiement du backend.

### Retours terrain n°2 — 2026-10-05 (MEDMEDBEN, Claude)

- **Étiquette par produit** : bouton sur chaque ligne du catalogue.
- **Sélection + export** : « Sélectionner » au catalogue → cocher → Exporter (PDF / Excel / CSV via
  `POST /products/export`) ou Étiquettes de la sélection.
- **Vente** : prix d'achat affiché sur chaque ligne du panier et dans « Modifier le prix ».
- **Un seul seuil** (seuil minimum) : stock de sécurité retiré des écrans et du calcul de réappro.
- **Accueil** : panier moyen, marge du jour (admin, calcul du rapport d'activité), ma caisse (ouverte, montant).
- **Assistant** (✦ / Ctrl+K) : actions préparées FR / darija / EN + guide d'utilisation.
- Preuves : backend lint/tsc OK, 163 unitaires, **651 e2e** ; app analyze 0, **532 tests** ; captures vérifiées.
- **Audits du lot** (2026-10-06) : 0 bloquant. Corrigés : recherche de l'assistant quand Catalogue/Stock est DÉJÀ
  ouvert (mixin `FollowsRequestedSearch`, contre-preuve) ; sélection qui traverse les recherches (elle garde les
  produits) et « Tout sélectionner » qui AJOUTE ; « Sélectionner » réservé à qui peut exporter ; limite 2 000 dite ;
  test « export sans cost.read = sans prix d'achat » (contre-preuve) ; caisse de l'accueil cloisonnée (test) ;
  paire d'export dans `export-guards.spec` ; calcul du tiroir réutilisé ; panier moyen en division entière.
  Preuves : 166 unitaires, 651 e2e ; app analyze 0, 535 tests.
- **Prochaine étape** : rebuild des apps et redéploiement du backend.

### Retours terrain — 2026-10-05 (MEDMEDBEN, Claude)

Liste de MEDMEDBEN traitée, chaque point testé et poussé sur `develop` :
- **Bug photo** (`2945c51`) : une photo HEIC/illisible était ignorée sans un mot → réencodage JPEG par le
  téléphone + message « Photo illisible ».
- **« Vendeur = vue admin » sur téléphone** : PAS une faille (le filtrage par rôle marche, 13 rubriques
  contre 21) ; la barre du bas montrait les 3 mêmes onglets. → onglets selon le rôle (`mobileTabOrder`).
- **Chèques retirés** (`d7194e6`) : code dans `sandbox/cheques/`, tag `avant-retrait-cheques`, base intacte.
- **TVA retirée** (`2ff8669`, `8ea4174`) : `NO_TAX` (0 %) pour toute nouvelle opération, gestion des taux et
  champ TVA supprimés ; code d'avant dans `sandbox/tva/`, tag `avant-retrait-tva`. ⚠️ Mettre à jour TOUTES
  les apps en même temps que le serveur (une ancienne app estime le panier avec TVA → vente hors ligne
  rejetée `SALE_TOTAL_CHANGED`).
- **Unités** (`9b83658`) : nouvelle unité = Pièce / Mètre / Boîte ; les anciennes restent lisibles.
- **Catalogue** : boutons Modifier / Supprimer (= retirer du catalogue, historique gardé) ; prix d'achat affiché.
- **Recherche par article / fournisseur** : `SearchPickerField` (transfert, commande, retour fournisseur,
  fournisseur principal) + filtre dans l'inventaire.
- **Accueil** : « Ajout rapide produit » (scan ou nom) ; graphiques `fl_chart` selon le rôle (`1217ecc`) :
  ventes 30 jours, meilleurs produits, état du stock.
- **Filtre par dates précises** (`8907bd5`, `11d2ae3`) : Ventes, Historique, Transferts, Devis, Achats,
  Rapports, et les fenêtres d'historique (achats client, commandes/retours fournisseur, prix, paiements).
- Preuves finales : backend lint/tsc OK, 164 unitaires, e2e 640 + ciblés (catalogue 59, transferts/devis 53,
  tableau de bord 15) ; app `flutter analyze` 0, **523 tests** ; captures de l'accueil vérifiées.
- **Audits du lot** (`reviewer` + `security-reviewer`) : 0 bloquant ; le point commun (un ANCIEN chèque en base
  ferait bouger la caisse à sa contre-passation, ou se rendrait en espèces) est corrigé par des gardes et prouvé
  (`test/legacy-cheques.e2e-spec.ts`, contre-preuve : 3/3 échouent sans les gardes). Points mineurs traités : docs
  TVA à jour, compatibilité des anciennes apps documentée, droits du bouton Supprimer alignés, `fl_chart` dans
  CONVENTIONS, code mort retiré. Preuves finales : 164 unitaires, **648 e2e (49 suites)**, app **523 tests**.
- **Prochaine étape** : VIDER les files hors ligne des appareils (tout synchronisé), puis rebuild des apps PC et
  téléphone (`git pull`, `dart run build_runner build`, build avec `--dart-define-from-file=config/prod.json`)
  et redéploiement du backend sur le VPS (`git pull`, `docker compose up -d --build`).

### Build Android profile — 2026-10-02

- Après le pull UX `42a25f0`, le build APK échouait car `flutter_secure_storage 11.0.0` exige `compileSdk 37`.
- Configuration alignée : `compileSdk 37`, AGP `9.4.0`, Gradle `9.6.0`.
- Preuves sur le code intégré : tests ciblés desktop **22/22** ; APK profile générée (**137,8 Mo**) ; reviewer **GO**.
- **Prochaine étape** : installer et essayer l’APK sur un téléphone (scanner et parcours mobile).

## 🏷️ Repère de compilation — `v0.4.0-rc2` (2026-09-25)

> Tags précédents, à ne PLUS utiliser : `v0.2.0-rc1` (elle précède le retrait de MinIO — l'agent de build
> tombe sur un `401 UNAUTHORIZED` en téléchargeant l'image, voir plus bas), `v0.3.0-rc1` (avant P1 n°18) et
> `v0.4.0-rc1` (avant la répétition de la recette : son `BUILD.md` ignore le piège pdfium et annonce de faux
> comptes de tests).
> `docs/BUILD.md` pointe sur le tag courant ; le mettre à jour EN MÊME TEMPS que le tag, sinon la recette
> envoie compiler une version périmée.

`main` est resté au **21/09** volontairement, avec une trentaine de commits de retard. Sa seule valeur est d'être un point de
retour dont on sait qu'il fonctionne : le merger avant la première compilation le ferait perdre au moment
précis où on en aurait besoin.

- **Ce que contient le tag** : P0 complète (dont le hors-ligne) + P1 n°13 à 18, MinIO et Redis retirés
  (un seul service externe : PostgreSQL ; un seul secret à générer : la clé JWT). Tests et audits passés.
  **Jamais compilé, jamais ouvert par un humain.**
- **Ce qu'il sert** : l'agent de build compile CE tag (voir `docs/BUILD.md`), pas une branche qui bouge.
- **Condition pour merger sur `main`** : l'application s'ouvre ET le contrôle du §8 de `BUILD.md` passe
  (créer un produit, le retrouver dans la liste). Alors seulement :
  `git checkout main && git merge --ff-only develop && git push origin main`.

Tant que cette condition n'est pas remplie, `main` ne bouge pas — quel que soit le nombre de tests verts.

## ✅ CORRECTIONS DE LA REVUE GÉNÉRALE — 2026-09-17 · **MEDMEDBEN** (à lire avant de coder)
Bilan de départ : `docs/revue-generale-2026-09-16.md`. Règles durcies ajoutées dans `CONVENTIONS.md` (« Invariants &
anti-récidive », 6 règles). Tout ce qui suit est poussé sur `develop`, **non mergé sur `main`** (re-revue d'abord).

**Bloquants — corrigés de façon GÉNÉRALISÉE**
1. **Caisse jamais négative** : `CashSessionsService.withdraw` = SEUL chemin de sortie d'espèces (annulation de vente,
   paiement fournisseur, contre-passation d'un règlement) → `CASH_INSUFFICIENT`. `deposit` pour les entrées hors vente.
2. **Idempotence de toutes les mutations d'argent** : `common/idempotency.ts` (`clientMutationId` OBLIGATOIRE, renvoi
   identique = même résultat, autre contenu = 409, envois simultanés relus) sur ventes, règlements clients, paiements
   fournisseurs, ouverture ET clôture de caisse, contre-passations. Migration additive `money_idempotency_and_reversals`.
   App : `core/mutation_keys.dart` garde la clé PAR INTENTION jusqu'au succès (fin du double paiement au réessai).
3. **Catalogue local** : synchro lancée par la coquille à chaque connexion + à l'entrée en Vente ; état affiché si vide.

**Stabilité**
- **Guard unique** : `FreshAccessGuard` GLOBAL sur toute écriture authentifiée (plus aucun `@UseGuards` à oublier) ;
  lecture sensible : `@RequireFreshAccess()` (comptes).
- Annulation/retour possibles sur produit désactivé (seules les SORTIES sont refusées) ; **unité figée** après mouvement.
- Tri en liste blanche + fin des N+1 (ventes, clients, fournisseurs, commandes).
- **Lint à zéro** (`.gitattributes` eol=lf, `argsIgnorePattern '^_'`) ; **e2e en un seul passage** sur une **base de test
  dédiée** `<base>_test` (créée, migrée et seedée par `test/global-setup.ts`, timeout 30 s) — la base de dev n'est plus touchée.
- Facture : numéro et date calculés sur le MÊME instant (plus de `FA-2026` daté 2027).
- **Tests de concurrence** (règle 6) : règlements simultanés, clôture pendant des ventes, changement d'année de
  numérotation, mutations offline concurrentes sur le même stock (`test/concurrency.e2e-spec.ts`).

**Décisions MEDMEDBEN 2026-09-16 — implémentées (serveur + app)**
- **Liste des caisses (ADMIN)** : `GET /cash-sessions` (filtres statut/caissier/période) ; app : onglet « Caisses » → rapport Z.
- **Échéance** : `dueDate` OBLIGATOIRE sur toute vente à crédit (aujourd'hui ou plus tard, interdite si soldée) ;
  `overdueAmount` sur la fiche client ; app : calendrier à l'encaissement à crédit, badge « En retard ».
- **Annulation de paiement par CONTRE-PASSATION** (jamais suppression) : `POST /payments/customer/:id/reverse` et
  `/payments/supplier/:id/reverse` (ADMIN, motif obligatoire, une seule fois, rejouable) + historiques
  `GET /customers/:id/payments`, `GET /suppliers/:id/payments` ; app : dialogue d'historique commun avec « Contre-passer ».

**Preuves (2026-09-17)** : backend `eslint` 0 erreur · **81** unit · **232** e2e (17 suites, un seul passage) ;
app `flutter analyze` propre · **+203 ~27**. Protections contre-éprouvées (garde retiré → test en échec) : caisse,
relecture concurrente, clé gardée, synchro coquille/Vente, guard global, produit désactivé, unité figée.

**Re-revue du 2026-09-20** — `reviewer` : **MERGE POSSIBLE** (preuves relancées par lui : 81 unit, 232 e2e en un
passage, app +203 ~27). Corrigé dans la foulée : `docs/permissions.md` commité (contre-passation, caisses, échéance) ;
« en retard » compté à partir du LENDEMAIN de l'échéance (une vente due aujourd'hui n'est plus en retard) ; toutes les
écritures de caisse passent par `CashSessionsService` (`withdraw`/`deposit`/`recordCashSale`) ; montants des messages
d'erreur en DA et non en centimes ; `npm run lint:check` (vérifie sans modifier, utilisable en CI) ; tests ajoutés :
échéance du jour, deux contre-passations simultanées, clôture pendant une contre-passation. Preuve : **81** unit ·
**235** e2e. `security-reviewer` (relancé le 2026-09-20) : **MERGE POSSIBLE**, aucun problème critique ni important, 5 mineurs
dont 4 corrigés dans la foulée : tri en liste blanche sur les historiques de paiements, en-têtes HTTP (`nosniff`,
`DENY`, `no-referrer`, `x-powered-by` retiré) et corps JSON borné à 128 ko, liste UNIQUE des routes d'argent
(`backend/test/money-routes.ts`) partagée entre l'aide de test et le test « sans clé → 400 » (une future route ne peut
plus y échapper), exemption des transitions d'état documentée dans `CONVENTIONS.md`. Non fait, tracé : passer
`SupplierPayment.clientMutationId` et `CashSession.openMutationId` en NOT NULL (migration additive, après stabilisation
des données) ; `helmet` si `/docs` est un jour exposé. Point assumé : une contre-passation passe par la caisse OUVERTE
de l'admin, pas par la session d'origine du caissier (décision du 2026-09-16, écrite dans `docs/permissions.md`).
Preuve finale : backend **81** unit · **235** e2e (un passage) · lint 0 ; app analyze propre · **+203 ~27**.
**`develop` est prêt à être mergé sur `main`** (en attente du feu vert de MEDMEDBEN).

### P0 #7 RÉCEPTIONS — CODE LIVRÉ (2026-09-20 · **MEDMEDBEN**)
Le stub 501 des réceptions est remplacé par la vraie feature (`backend/src/receptions/`, `app/lib/features/receptions/`).
- **La dette fournisseur naît à la RÉCEPTION** : `ReceptionLine.lineTotalTtc` fige le TTC (TVA prise sur la ligne de
  COMMANDE quand la réception y est rattachée, sinon celle du produit) et `SuppliersService.debt` vaut désormais
  **reprise + marchandise reçue − paiements**. Une reprise révisée ne peut plus descendre sous `payé − reçu`.
- **Surlivraison refusée** : jamais plus que le reste à recevoir d'une ligne, y compris en CUMULANT deux lignes du même
  bon. Contre-épreuve : garde retirée → le test échoue.
- **Même verrou que l'annulation** : `PurchaseOrdersService.lockOrder` (le `SELECT … FOR UPDATE`) est devenu le point
  d'entrée UNIQUE, partagé par modification, confirmation, annulation et réception. Contre-épreuve : verrou remplacé par
  une simple lecture → le test « annulation et réception simultanées » laisse commande annulée ET stock entré.
- Réceptions partielles : une commande en accepte plusieurs, son statut suit le cumul (PARTIELLEMENT_RECUE puis RECUE) ;
  une commande soldée, annulée, brouillon ou seulement envoyée n'en accepte aucune.
- Le stock n'entre que par `StockLedgerService` (règle 2), `Product.lastPurchasePriceHt` suit le dernier prix reçu
  (règle 5), tout est audité, et la réception porte un `clientMutationId` obligatoire (elle est dans `MONEY_ROUTES`).
- Numéro `BR-AAAA-NNNNN` par le générateur unique (`DocumentType.RECEPTION`, migration additive).
- **App** : action « Réceptionner la marchandise » sur une commande engagée (ADMIN|MAGASINIER + `reception.create`),
  reste à recevoir pré-rempli, emplacement obligatoire, surlivraison bloquée avant l'envoi, clé d'idempotence stable
  par formulaire ; « Réceptions enregistrées » liste les bons d'une commande.
- `src/generated/` est sorti du périmètre eslint : `prisma generate` rendait le lint rouge sans raison.

**Audits P0 #7** — `reviewer` **PAS OK** (1 bloquant) · `security-reviewer` **NON CONFORME** (2 importants) → corrigés :
- **Bloquant : le dialogue « Réceptions enregistrées » affichait son propre code.** Trois interpolations Dart étaient
  échappées ; Dart compile, `flutter analyze` ne dit rien, et aucun test n'ouvrait cet écran. Corrigé, et un test
  ouvre désormais réellement le dialogue et vérifie que le montant est FORMATÉ (il échoue si le code réapparaît).
- **Important : le prix d'achat venait du bon de réception.** Un magasinier pouvait donc réécrire le prix confirmé par
  l'admin, donc la dette fournisseur ET le coût de marge (règle 5). Désormais, sur une ligne rattachée à une commande,
  le prix (comme la TVA) vient de la COMMANDE ; celui du bon est ignoré. Test : bon à 1 centime sur une commande à
  1 200,00 → dette et coût à 1 200,00.
- **Important : la réception hors commande était ouverte au magasinier.** Sans commande, c'est un achat complet (stock,
  dette, coût) sans engagement d'un admin. Réservée à l'ADMIN, décision écrite dans `docs/permissions.md`.
- `Reception.totalTtc` figé (migration additive avec backfill) : la dette fournisseur se somme par `groupBy` au lieu de
  charger toutes les lignes de tous les bons de la page.
- Un produit présent sur deux lignes d'un même bon : le coût retenu est celui de la DERNIÈRE ligne du bon, plus celui
  que l'ordre de verrouillage désignait au hasard.
- Clé d'idempotence complétée (ligne de commande et note comprises), motif décimal des quantités inscrit au contrat
  OpenAPI (400 au lieu d'un 422 tardif), lecture des réceptions commentée, clé d'intention libérée sur 409 `CONFLICT`
  côté app (sans quoi chaque nouvel essai rejouait le même conflit).

**Tracé, non fait** (à traiter avant la mise en service) :
- ~~Commande partiellement reçue sans reliquat à venir~~ → **fait le 2026-09-20** (statut `CLOTUREE`, voir plus bas).
- `ReceptionLine.note` (colonne du schéma Phase 0) n'est alimentée par rien.
- `$transaction` sans `timeout` explicite avec jusqu'à 200 lignes : plafond Prisma par défaut à 5 s, comme partout
  ailleurs dans le projet.
- La réception est **en ligne uniquement** : `MutationType.RECEPTION` n'a pas de handler de synchronisation.

**Preuve (2026-09-20, après corrections)** : backend `lint:check` 0 · **81** unit · **246** e2e (18 suites, un seul
passage) ; app `flutter analyze` propre · **+209 ~27**.

### 🧹 REMISE À NIVEAU AVANT DE CONTINUER (2026-09-20 · **MEDMEDBEN**)
Demande : « je ne veux plus d'erreurs de base ». Quatre points traités.

**1. Commande partiellement reçue sans reliquat à venir** (trou trouvé la veille) :
nouveau statut `CLOTUREE` + `POST /purchase-orders/:id/close` (ADMIN, motif obligatoire, même verrou
`lockOrder` que la réception, audité). Refusé sur une commande sans réception (elle s'annule) et sur une
commande déjà soldée ; plus aucune réception après clôture ; ce qui est reçu reste reçu (règle 7).
Côté app : action « Clôturer le reliquat » (ADMIN), motif obligatoire. Preuve : 2 e2e + 1 test widget.

**2. Le projet est déployable.**
- `backend/Dockerfile` (deux étages, utilisateur non-root, `migrate deploy` au démarrage) et
  `.dockerignore` (ni `.env`, ni tests, ni `.git`). **Image construite ET démarrée** : `/api/health` → 200,
  route protégée → 401, en-têtes de sécurité présents, migrations appliquées.
- **Défaut trouvé au passage : l'application ne démarrait pas en production.** Le client Prisma généré
  s'importait avec l'extension `.ts` explicite ; le JS compilé gardait `require('./internal/class.ts')`.
  Corrigé à la source : `importFileExtension = ""` sur le générateur Prisma — sans extension, `tsc`,
  `ts-node` et `jest` résolvent tous le `.ts` à la compilation et le `.js` à l'exécution. (Premier essai,
  `rewriteRelativeImportExtensions`, réglait le build mais cassait `ts-node` : seed et tests d'intégration.)
  Personne n'avait jamais exécuté le build compilé.
- `prisma` et `dotenv` passent en dépendances de PRODUCTION (la CLI sert au démarrage du conteneur) ;
  `prisma7.config.ts` renommé `prisma.config.ts` (nom que la CLI attend).
- **NestJS 10 → 11** + `overrides` npm (`multer`, `deepmerge-ts`, `mysql2`) : `npm audit` passe de
  **21 vulnérabilités (8 hautes)** à **4 modérées**, toutes dans l'arbre de `minio`. Elles ne sont PAS
  corrigeables : les versions corrigées de `decode-uri-component` et `stream-json` sont ESM pur et
  casseraient minio à l'exécution (projet CommonJS). À revoir à la prochaine version de `minio`.
- **MinIO n'est plus exposé** : route Traefik supprimée (le backend sert les fichiers lui-même, aucune URL
  pré-signée). Service `minio-init` : crée le bucket et un **compte de service limité à ce seul bucket** ;
  le compte root vit dans `.env.minio-root`, chargé par MinIO seul — le backend ne l'a jamais.
- **Signature Android** : la release n'est plus signée avec la clé de debug. `key.properties` (jamais
  versionné, `*.jks` ignorés) + `isMinifyEnabled`. ⚠️ **Non prouvé sur ce poste** : le build APK échoue sur
  un NDK Android corrompu (dossier vide dans le SDK) — problème de machine, à refaire après réinstallation.

**3. Relecture humaine : de quoi relire enfin.** L'outil de capture couvre maintenant **31 écrans**
(réception desktop et mobile, clôture du reliquat, liste des caisses ajoutés) et **tourne vert**. Deux vrais
défauts trouvés en le remettant en marche :
- `CatalogSyncController.refresh()` écrivait l'état d'un provider **détruit** (déconnexion ou fermeture
  pendant une synchro) → garde `ref.mounted`.
- Les droits ADMIN du jeu de test ne reflétaient plus `ROLE_PERMISSIONS` : l'admin de capture ne voyait ni
  « Vente » ni les réceptions. Complétés.
  Captures écrites dans le dossier passé à `--dart-define=CAPTURE_OUT=…`.

**4. `main` créée et alignée sur `develop`** (commit `7693fbc`), après correction de tous les points
bloquants des audits. À noter : `main` n'avait **jamais existé** dans le dépôt — `develop` reste la branche
de travail ET la branche par défaut du dépôt distant.

**Corrections de l'audit sécurité du 2026-09-20** : le bloc `environment:` du service `minio` **vidait**
`MINIO_ROOT_USER`/`MINIO_ROOT_PASSWORD` (`${...}` s'interpole depuis `.env`, jamais depuis un `env_file`, et
`environment` prime) — MinIO aurait démarré sans identifiants et le provisionnement aurait échoué. Bloc
supprimé, rendu vérifié. Aussi : rotation du secret du compte de service prise en compte, `minio-init` attendu
en `service_completed_successfully` (le backend n'a pas le droit de créer le bucket), action d'audit `CLOSE`
distincte de `CANCEL` (migration additive), droits ADMIN du jeu de captures alignés sur les 39 permissions.

⚠️ **Incident machine du 2026-09-21** : les conteneurs ET les volumes Docker de `gestion-magasin`
(`infra-postgres-1`, `infra-minio-1`) avaient disparu — base de développement locale perdue (données de seed
uniquement, aucune perte réelle). Recréés depuis `infra/docker-compose.dev.yml` puis migrés et re-seedés.
Les conteneurs de l'autre projet de la machine tournent sur d'autres ports (5433, 9002-9003) : aucun conflit.

**Corrections de la revue du 2026-09-21** (elle avait conclu **PAS OK**, 2 bloquants) :
- **Bloquant : sur un serveur neuf, personne n'aurait pu se connecter.** Le seed — seule voie d'existence du
  premier compte (règle 14, aucune inscription publique) — utilisait `ts-node` et `tsconfig.seed.json`, tous
  deux absents de l'image de production. Le script est passé en `src/seed.ts`, donc **compilé** avec le reste,
  et le conteneur enchaîne désormais migrations → seed → démarrage. **Prouvé sur une base VIERGE** : le
  conteneur démarre, migre, seede, et l'admin se connecte (HTTP 200 sur `/api/auth/login`).
- **Bloquant : `.env.minio-root` n'était pas ignoré par Git** — `.env` ne couvre que ce nom exact. Corrigé par
  `.env.*` + `!.env.*.example`, vérifié avec `git check-ignore`.
- **Le durcissement MinIO n'avait jamais été exercé** : la preuve Docker tournait avec le compte ROOT de la
  base de développement. Refait avec un compte de service **réellement limité au bucket** : le backend démarre,
  et `StorageService` ne tente plus de créer le bucket (droit qu'il n'a pas) — il exige qu'il existe et, si ce
  n'est pas le cas, refuse de démarrer avec un message exploitable au lieu de « Valid and authorized
  credentials required ».
- `minio-init` ne reçoit plus tout `.env` (JWT, mot de passe PostgreSQL, `DATABASE_URL`…) : moindre privilège.
- `postgres` a une sonde de santé et le backend l'attend : le `migrate deploy` du démarrage ne peut plus tomber
  au tout premier lancement.
- Ménage : chaîne `mc admin` ramenée à une ligne (les deux branches de repli ne s'appliquaient jamais), copie
  morte de `src/generated` retirée de l'image (4,2 Mo), `tsconfig.build.json` et deux commentaires purgés du
  nom `prisma7.config.ts`, `CLOTUREE` ajouté à la machine à états (`docs/plan.md`, `schema.prisma`), clôture
  inscrite dans `docs/permissions.md`, dette obsolète barrée ci-dessus, magasin de clés en PKCS12 des deux
  côtés, et `npm audit` annoncé à sa vraie valeur (**4** modérées, pas 3).

**Preuve (2026-09-21)** : backend `lint:check` 0 · **81** unit · **248** e2e (18 suites, un seul passage) ·
image Docker reconstruite, démarrée sur une **base vierge** avec un compte MinIO **restreint**, premier admin
connecté ; app `flutter analyze` propre · **+210 ~31** · **31 captures** produites.

### 🚧 P1 bis — COMPLÉTUDE (revue fonctionnelle du 2026-09-27 · **MEDMEDBEN**)
Revue « chaque fonction de la spec a-t-elle un ÉCRAN ? » demandée par MEDMEDBEN après son test desktop ; il a
validé TOUTES les corrections et propositions (`docs/plan.md` § P1 bis, n°21d → 21n), plus le **prix d'achat du
produit** (jamais affiché, et absent pour un produit créé sans réception — n°21f).

**21d — Historique des ventes (livré)** : onglet « Historique » de Ventes (ADMIN|VENDEUR + `sale.create`, le
vendeur ne voit que SES ventes — règle serveur existante). Recherche serveur (`GET /sales?q=` : n° de ticket,
de facture ou nom du client — ajouté), périodes aujourd'hui / 7 j / 30 j / tout, 200 plus récentes avec
avertissement si tronqué. Détail : lignes, HT/TVA/TTC, encaissé, reste dû et échéance ; **Réimprimer** (ticket
ou facture) ; **Émettre la facture** d'un ticket après coup (`invoice.issue`) ; **Annuler la vente** (ADMIN +
`sale.cancel`, après confirmation ; une vente facturée ne s'annule pas → avoir, n°21l). `SaleDto` porte désormais
`customerName` et `sellerName`. Ventes en file sur le poste absentes (pas définitives, règle 8).

**21e — Fiche client complète (livrée)** : formulaire unique création / modification (nom, téléphone, e-mail,
adresse, notes, actif) ; **tarif et plafond de crédit** seulement pour ADMIN + `price.manage` (champs absents
et JAMAIS envoyés pour le vendeur — le serveur refuse de toute façon). Fiche : total acheté · payé · reste ·
en retard. Serveur : `CustomerDto.totalPurchased` / `totalPaid`, calculés par `SalesService.customerAccounts`
(une seule règle, 2 requêtes par page) dont `customerDebts` dérive.

- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **144 unit** · **581 e2e** (+ recherche par numéro,
  + totaux client du scénario dettes §35) ; app `flutter analyze` propre · **+440 ~46** (+ historique : recherche,
  réimpression, pas d'annulation pour le vendeur ; annulation admin après confirmation ; fiche client vendeur
  sans tarif/plafond, admin avec). Contre-épreuve : garde d'annulation retirée → test en échec.

**Audits 21d/21e** — `reviewer` : **OK** (5 mineurs) ; `security-reviewer` : **NON CONFORME** (1 moyen, 3
faibles). Tout appliqué :
- 🟠 **Moyen — le total acheté d'un client était un chiffre d'affaires lisible par le magasinier et par le vendeur**
  (qui additionnait les ventes de ses collègues), contraire à `docs/permissions.md` (« aucun CA »). Désormais
  `totalPurchased` / `totalPaid` = **ADMIN seul**, `null` sinon (`CustomersService.forViewer`, sur les 4 routes
  qui rendent une fiche) ; l'app ne les affiche que présents. e2e : vendeur et magasinier reçoivent `null`
  (fiche et liste) ; contre-épreuve (garde retirée) → échec.
- Cloisonnement de la recherche `q` prouvé : un vendeur ne trouve ni le n° ni le client d'une vente d'un collègue
  (e2e). **Défaut de MON test trouvé par la contre-épreuve** : la première version passait même sans le filtre
  (la vente de départ était refusée — plafond 0 — et on cherchait « undefined ») ; corrigé (201 imposé, l'admin
  la trouve), contre-épreuve refaite → échec.
- Recherche par client et par n° de facture (e2e) ; vente ANNULÉE exclue du total acheté (e2e).
- Tarif / plafond envoyés seulement s'ils changent (un tarif depuis désactivé ne bloquait plus toute
  modification de la fiche) ; code mort `createCustomer` retiré ; export des ventes : noms repris du `SaleDto`
  (une source) ; `SalesService.balances()` au lieu de deux recopies ; miroir exact de la facturation
  (ADMIN|VENDEUR + `invoice.issue`).
- Non corrigé (faible, accepté) : recherche `contains` sans index trigram (à l'échelle d'un magasin) ; `%` non
  échappé (reste dans le périmètre de l'utilisateur).

**21f — Prix d'achat du produit (livré)** : `purchasePriceHt` (centimes, ≤ 20 M DA) à la **création** et en
**PATCH tant que le coût est inconnu** ; connu, il ne change plus que par les réceptions (règle 5 — 409 sinon ;
renvoyer la même valeur n'est pas une erreur). Droit **`price.manage`** (`ProductsService.assertCanSetCost`,
prouvé par test unitaire — aucun rôle par défaut n'a `product.write` sans lui). Import : colonne « Prix d'achat
HT » (apostrophe du clavier acceptée dans tous les en-têtes). App : colonnes **Vente HT / Achat HT** du tableau
catalogue (tarif par défaut), ligne « Vente · achat » sur mobile, champ dans la fiche (admin, coût inconnu) ou
coût affiché en lecture.
- **Audits 21f** — `security-reviewer` : **CONFORME** (3 faibles) ; `reviewer` : **PAS OK** (2 importants).
  Appliqué :
  - 🟠 **Course PATCH / réception** : la réception écrit le coût sans le verrou produits ; un PATCH simultané
    pouvait écraser le coût réceptionné (règle 5). Le PATCH verrouille désormais la LIGNE produit
    (`FOR UPDATE`) avant de lire.
  - 🟠 **Une faute de frappe devenait irréversible** (et un coût trop haut bloquait la vente : il est le
    plancher). Nouvelle règle, fidèle à la règle 5 : le coût se saisit ET se corrige **tant qu'aucune
    réception n'existe** pour le produit (`ReceptionLine`) ; ensuite 409. La limite signalée plus haut
    n'existe donc plus. e2e : coût saisi remplacé par la réception puis figé (contre-épreuve : garde retirée →
    échec) ; coût saisi = plancher de vente (`PRICE_BELOW_COST` dessous, vente acceptée dessus).
  - Libellé « (dernière réception) » retiré (le coût peut venir d'une saisie) ; message du plancher : 0 = tarif.
  - ⚠️ **À trancher (MEDMEDBEN)** — faible F1 : l'historique des RÈGLEMENTS d'un client est lisible par les trois
    rôles (préexistant). Réserver au vendeur + admin (le magasinier n'encaisse pas) ? Sans décision, inchangé.

**21g — Remise sur une vente (livrée)** : bouton « Remise » sur chaque ligne du panier pour ADMIN + `sale.discount`
(miroir du serveur) ; remise HT en centimes, **bornée comme au serveur** (jamais plus que la ligne, jamais un net
sous le coût × quantité) ; estimation locale identique (TVA sur le NET) ; envoyée en vente ET en devis créé du
panier ; affichée sur la ligne et dans le détail d'une vente passée. Le vendeur n'a pas le bouton (le serveur
refuse de toute façon : `DISCOUNT_NOT_ALLOWED`, déjà prouvé en e2e).
- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **146 unit** · **587 e2e** ; app `flutter analyze`
  propre · **+444 ~46** (estimation avec remise ; remise admin bornée puis envoyée ; pas de bouton vendeur).

**Audits 21g** — `security-reviewer` : **CONFORME** (3 faibles) ; `reviewer` : **PAS OK** (1 important). Appliqué :
- 🟠 **Une remise validée pouvait devenir invalide** (quantité baissée, prix baissé, client au tarif gros) : le
  total affiché était faux et, HORS LIGNE, le ticket partait puis était rejeté à la synchro, client parti.
  `estimateCart` revérifie chaque remise avec la borne du serveur (`maxLineDiscountHt`, une seule définition,
  aussi utilisée par la saisie) : encaissement ET devis bloqués, ligne signalée « à corriger ». Retirer une remise
  (0) est toujours permis. Tests : bornes (quantité décimale et arrondi, sans coût = plus bas tarif, prix sous le
  plancher → 0), remise puis « Moins » → bloqué ; contre-épreuve (revérification retirée) → 2 tests en échec.
- Sécu F1 : une remise, même sans prix modifié, est tracée dans le journal comme un écart au tarif (vente, devis,
  conversion) — e2e. F2 : verrou produit allégé en `FOR NO KEY UPDATE` (ne bloque plus les ventes du produit).
- Tests : la remise part avec le devis ; renvoyer le même coût après une réception → 200.
- ⚠️ **À trancher (MEDMEDBEN)** — sécu F3 : une remise accordée par un admin dans un DEVIS reste valable à la
  conversion même si cet admin a été rétrogradé entre-temps (le plancher est revérifié). Choix actuel : la
  remise est accordée à la création du devis. À confirmer.
- ℹ️ Hors ligne, une remise au maximum met le net PILE sur le plancher : une réception à un prix plus haut
  pendant la coupure ferait rejeter le ticket à la synchro (contrat de synchronisation, voulu).
- Non fait : l'écran Devis n'affiche pas le détail des lignes (ni donc la remise) — le PDF du devis, si.

**21h — Paramètres (livré)** : entrée de menu « Paramètres » (ADMIN avec `price.manage` ou `settings.manage`).
- **Identité du magasin** imprimée sur tickets, factures, devis, bons : table `StoreSettings` (une ligne ;
  migration ADDITIVE `20260927235542_store_settings`, créée et vérifiée par `db-migrator` : un seul
  `CREATE TABLE`). Chaque champ vide retombe sur `STORE_*` de l'environnement — un déploiement existant ne
  change pas. `GET/PATCH /settings/store` (ADMIN + `settings.manage`), audité. `storeIdentity` déplacé dans
  `settings/store-settings.ts`, lu en base par les 3 générateurs de documents ; facture refusée sans NIF + RC
  (« à renseigner dans Paramètres »).
- **Tarifs et taux de TVA** : `PricingService` — créer, renommer, désigner par défaut (UN seul : l'ancien perd
  le titre), (dés)activer ; le défaut ne se désactive pas ; codes uniques ; taux 0-100 à 2 décimales ; nouveau
  taux = ventes FUTURES ; tout audité. `POST/PATCH /pricing/{tiers,tax-rates}` (ADMIN + `price.manage`) ;
  `?includeInactive=true` pour l'écran.
- App : écran Paramètres (identité : n'envoie que les champs changés ; tarifs et taux : menus limités aux gestes
  acceptés par le serveur) ; la TVA redescend par la synchro du catalogue.
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **146 unit** · **593 e2e** (+ `settings.e2e` : 5,
  dont facture refusée sans RC puis acceptée une fois le RC saisi) ; app `flutter analyze` propre · **+448 ~46**.

**21i — Commande fournisseur : dates ; e-mail fournisseur (livré, app seule — le serveur les acceptait déjà)** :
« Livraison prévue » et « Échéance de paiement » (facultatives, jours locaux AAAA-MM-JJ) dans le formulaire de
commande, envoyées à la création, effacées par `null` en modification ; liste des achats : date de livraison,
**« EN RETARD »** pour une commande engagée (confirmée / partiellement reçue) dont la date est passée, échéance.
Fiche fournisseur : champ e-mail. Test : dates au format jour, effacement par `null`. **Preuve** : app `flutter
analyze` propre · **+449 ~46** (backend inchangé). Audit : groupé avec 21j (petit périmètre, app seule).

**Audits 21h** — `security-reviewer` : **CONFORME** (1 moyen, 5 faibles) ; `reviewer` : **PAS OK** (4 importants).
Tout appliqué :
- 🔴 **Le seed écrasait les réglages de l'admin à CHAQUE démarrage du conteneur** (TVA19 revenait à 19 %, DETAIL
  redevenait défaut → deux défauts, renommages perdus). Le seed crée ce qui manque et ne réécrit plus rien ; le
  défaut n'est posé que s'il n'en existe aucun. e2e : seed relancé après réglages → réglages intacts, un seul
  défaut ; contre-épreuve (ancien seed) → échec.
- 🟠 **Facture : identité FIGÉE à l'émission** (règle 11 — migration additive `sale_issuer_snapshot`, colonne
  `Sale.issuerSnapshot`, par `db-migrator`) : une facture réimprimée reste celle émise. Et les mentions (NIF + RC)
  sont vérifiées AVANT d'attribuer le numéro : plus jamais un numéro consommé sans facture imprimable. e2e : sans
  NIF/RC → 422, compteur inchangé ; mentions retirées APRÈS émission → la facture se réimprime quand même.
  Contre-épreuves : les deux gardes retirées → échecs. La suite des ventes pose ses mentions en base.
- 🟠 Client rattaché à un tarif DÉSACTIVÉ : l'app appliquait encore ce tarif (409 « le tarif a changé » à chaque
  essai) ; elle retombe maintenant sur le défaut, comme le serveur (test). Hors ligne, la liste des tarifs est
  inconnue : l'app garde le tarif du client et le serveur tranche à la synchro (limite notée).
- 🟠 `null` dans une modification de tarif/taux → 400 (c'était une 500) ; messages en français.
- 🟠 Logique de l'identité sortie du contrôleur (`SettingsService`, ligne verrouillée).
- Identité : arabe, emoji, retours à la ligne REFUSÉS (400) — illisibles sur les PDF (polices WinAnsi) ; pas
  d'audit quand rien ne change ; message précis « pas de prix dans le tarif appliqué » ; le taux de TVA PAR
  DÉFAUT est présélectionné à la création d'un produit (il ne servait à rien) ; avertissement dans Paramètres :
  changer un taux fait refuser les ventes hors ligne antérieures ; test de métadonnées des gardes (admin SANS
  `price.manage` / `settings.manage`).
- Non fait (accepté) : pas d'index unique partiel sur `isDefault` (écritures sérialisées, seed corrigé) ; le
  plancher sans coût compte encore les tarifs désactivés (règle provisoire du 2026-09-22 — à trancher) ; une valeur
  `STORE_*` de l'environnement ne s'efface pas depuis l'écran (elle est la valeur de repli).
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **600 e2e** ; app `flutter analyze`
  propre · **+449 ~46**.

**21j — Notifications planifiées (livré)** : `RemindersService` (`src/notifications/reminders.service.ts`) —
balayage au démarrage puis toutes les heures (`REMINDERS_INTERVAL_MS`, défaut 1 h, 0 = désactivé ; minuteur Node,
aucune dépendance), sous verrou (une instance à la fois), **idempotent** : au plus un rappel par objet, par type
et par jour local. Les 7 types jamais émis le sont désormais :
- RETARD_FOURNISSEUR : commande confirmée / partiellement reçue, livraison prévue dépassée → admin + magasinier ;
- DETTE_FOURNISSEUR : échéance de paiement dans 3 jours ou dépassée, fournisseur encore créancier → admin ;
- ECHEANCE_CLIENT / DETTE_CLIENT_RETARD : vente à crédit due dans 3 jours / en retard, avec un reste réel (un
  acompte général qui solde le client = aucun rappel) → admin + le vendeur de la vente ;
- TACHE_DU_JOUR / INVENTAIRE_A_FAIRE (tâche COMPTAGE) : prévue aujourd'hui → l'assigné ; TACHE_EN_RETARD :
  échéance dépassée et non terminée → l'assigné + l'admin.
Au plus 200 rappels par type et par balayage (garde-fou). App : un rappel de tâche ouvre l'écran « Tâches ».
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **603 e2e** (+ `reminders.e2e` : bons
  destinataires, rien si soldé, second balayage = rien de plus, lendemain = retards résolus non rappelés) ;
  contre-épreuves (anti-doublon retiré ; filtre « client soldé » retiré) → échecs. App `flutter analyze` propre ·
  **+449 ~46**.
- ⚠️ Limite : les rappels sont relus à chaque balayage (état, pas événements) — un rappel manqué pendant un arrêt
  du serveur part au balayage suivant ; un rappel du jour n'est pas repoussé s'il a été lu.

**Audits 21i + 21j** — `security-reviewer` : **NON CONFORME** (2 moyens) ; `reviewer` : **PAS OK** (4 importants).
21i conforme. Appliqué sur 21j :
- 🟠 **Famine silencieuse** (prouvée par l'audit : 401 ventes soldées → plus AUCUN rappel) : les requêtes prenaient
  les plus anciennes lignes, soldées comprises, AVANT de filtrer. Ventes et commandes impayées sont désormais
  sélectionnées EN SQL avant la limite.
- 🟠 **Dette fournisseur par commande** : reste = réceptions de LA commande − ses paiements, plafonné par le solde
  du fournisseur ; une commande échue sans réception ne rappelle rien (la dette naît à la réception).
- 🟠 **Vendeur passé magasinier** : ne reçoit plus de rappels de vente (il ne les lit plus). 🟠 **Admin qui a
  vendu** : un seul rappel, plus deux. Reste rappelé plafonné par la dette réelle du client (acompte partiel).
- 🟠 **Commande confirmée : ses DATES se modifient** (seules, auditées ; lignes/note restent refusées) — sinon un
  nouveau délai annoncé par le fournisseur donnait un rappel « en retard » chaque jour. App : action « Changer
  les dates ». Dates de commande au format JOUR seulement (une heure avec fuseau décalait le jour).
- `REMINDERS_INTERVAL_MS` vide = défaut (1 h) ; désactivation volontaire journalisée. Cache de la dette par
  fournisseur (plus de N+1). Préexistant corrigé : modifier une commande EFFAÇAIT sa note ; sélecteur de date qui
  refusait une date ancienne.
- Tests : dette par commande (montant exact), commande non reçue, admin-vendeur, ex-vendeur, plafond ; contre-
  épreuves (3) → échecs ; commande confirmée : dates 200, date avec fuseau 400, dates + note 409.
- Non fait : preuve e2e de la famine à 400+ lignes (le filtre SQL la rend structurelle) ; la clé d'idempotence
  est par objet/jour, pas par destinataire (un admin créé dans la journée reçoit les rappels le lendemain).
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **605 e2e** ; app `flutter analyze`
  propre · **+449 ~46**.

**21k — Mouvements de caisse manuels (livré)** : `POST /cash-sessions/:id/movements` — ENTREE (monnaie apportée),
SORTIE (dépense payée en espèces), PRELEVEMENT (vers le coffre / la banque) ; motif obligatoire ; caisse OUVERTE ;
le tiroir ne descend jamais sous 0 (`CASH_INSUFFICIENT`, par le chemin unique `withdraw`) ; vendeur : SA caisse
(404 sinon), admin : toutes ; audité ; **idempotent** (`clientMutationId` — migration ADDITIVE
`cash_movement_mutation_id` par `db-migrator` : colonne nullable + index unique ; route ajoutée au contrat des
routes d'argent, qui prouve le 400 sans clé). Comptés dans le rapport Z (entrées / sorties). App : menu
« Mouvement de caisse » dans la barre de caisse (montant, puis motif), clé d'intention stable
(`runMoneyMutation`) ; en ligne seulement (une caisse encore en file n'a pas le menu).
- **Défaut trouvé par le test d'écran** : un champ de dialogue était libéré pendant l'animation de fermeture
  (erreur Flutter) — même motif dans l'écran Paramètres. Dialogue partagé `ui/widgets/fields_dialog.dart` qui
  possède ses champs ; aucune autre occurrence dans l'app.
- **Preuve (2026-09-28)** : backend lint 0 · e2e caisse / contrat d'argent / synchro caisse **16/16** (dont :
  entrée, rejeu même clé sans double effet, même clé autre montant 409, sortie, prélèvement > tiroir 422, motif
  vide 400, type inconnu 400, caisse d'un collègue 404, caisse clôturée 409, rapport Z juste, 3 audits) ; app
  `flutter analyze` propre · **+450 ~46**.

**Audits 21k** — `reviewer` : **PAS OK** (1 important) ; `security-reviewer` : **CONFORME avec réserves** (2 moyens).
Appliqué :
- 🟠 **Clé d'idempotence** : elle contenait le MOTIF ; ressaisi autrement après une coupure, la même sortie
  d'argent passait deux fois. Clé = caisse + type ; le serveur compare aussi le motif au rejeu (autre contenu →
  409, la clé est libérée, l'utilisateur vérifie). Test : réponse perdue puis motif retapé → MÊME clé ;
  contre-épreuve (motif remis dans la clé) → échec.
- 🟠 **Une sortie fictive masquait un écart sans que rien ne le montre** : le rapport Z (clôture ET consultation
  admin, désormais relu au serveur) liste chaque entrée / sortie / prélèvement avec montant, auteur, motif, heure.
- 🟠 **Dépassement d'entier bloquant la clôture** : une entrée qui porterait le tiroir au-delà du plafond d'un
  montant est refusée (422).
- Motif fait d'espaces refusé (400) ; audit : clé du mouvement + titulaire de la caisse ; barre de caisse relue
  même après un refus ; e2e : l'admin agit sur la caisse d'un vendeur.
- Non fait (accepté) : clés d'intention en mémoire seulement (préexistant, toutes les mutations d'argent en
  ligne) ; verrou pris avant le contrôle d'appartenance (quelques ms, ids non exposés aux vendeurs).
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **605 e2e** ; app `flutter analyze`
  propre · **+452 ~46**.

**21l (partie 1) — Retours client et factures d'avoir (livré)** — migrations ADDITIVES par `db-migrator` :
`20260928140000_returns_credit_notes` (modèles de retours client ET fournisseur, enum `RefundMethod`, valeurs
`RETOUR_CLIENT` / `AVOIR` / `RETOUR_FOURNISSEUR` et `SALE_RETURN` / `SUPPLIER_RETURN`) et
`20260928150000_customer_payment_sale_return` (`CustomerPayment.saleReturnId`).
- `POST /sales/:id/returns` (ADMIN + `sale.cancel` ; idempotent ; route au contrat d'argent) : lignes + quantités
  (au plus le non encore rendu), UNE transaction : stock RETOUR_CLIENT (journal), numéro RC-AAAA-NNNNN, audit.
  Montants au prorata de la ligne vendue (nette de remise) ; le DERNIER retour d'une ligne prend le reste exact.
- Remboursement **ESPECES** : sortie de la caisse ouverte de l'opérateur, au plus ce que le client a réellement
  payé sur la vente. **DETTE** : un règlement « Avoir RC-… » rattaché à la vente (`saleReturnId`) — toutes les
  formules de dette existantes (fiche, retard, reste de la vente, rappels, accueil) le comptent sans règle
  nouvelle ; il ne se contre-passe PAS (409) ; au plus le reste dû.
- Vente **facturée** : **facture d'avoir AV-AAAA-NNNNNN** (numéro serveur, séquentiel sans trou, mentions vérifiées
  AVANT le numéro, identité figée) ; `GET /sales/returns/:id/pdf` (avoir A4 ou bon de retour).
- Une vente qui a des retours ne s'annule plus (409 : elle doublerait les retours).
- **CA net des retours** : rapport d'activité (CA, TVA, quantités, coût, marge, catégories, courbe par jour ;
  `returnsHt`/`returnsTtc` rendus à part) et CA du jour de l'accueil.
- App : détail d'une vente → « Retour d'articles » (quantités bornées, espèces / déduction de la dette, motif),
  liste des retours avec « Imprimer l'avoir » ; clé d'intention stable.
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **611 e2e** (+ `sale-returns.e2e` : 6 —
  espèces, dernier retour = reste exact, sur-retour 422, rejeu, dette + avoir non contre-passable, espèces
  refusées sur impayé, avoir AV + PDF + audit, ADMIN seul, CA net) ; contre-épreuves (3 gardes) → échecs ; app
  `flutter analyze` propre · **+453 ~46**.
- ⚠️ **À confirmer (MEDMEDBEN)** : retours réservés à l'ADMIN ; en ligne seulement ; « les plus vendus » (rapport
  produits) ne déduit pas encore les retours.

**21l (partie 2) — Retours fournisseur (livré)** : `POST /supplier-returns` (ADMIN|MAGASINIER + `reception.create`,
gardes de la réception dont c'est l'opération inverse ; idempotent ; route au contrat d'argent), `GET
/suppliers/:id/returns`, `GET /supplier-returns/:id/pdf` (bon de retour A4). UNE transaction : stock
RETOUR_FOURNISSEUR (journal), numéro RF-AAAA-NNNNN, audit.
- **Prix jamais saisi** : celui de la dernière réception de ce produit chez ce fournisseur ; TTC au prorata du TTC
  figé à cette réception (ce qui avait augmenté la dette). **Quantité bornée** par le reçu de ce fournisseur non
  encore renvoyé.
- Journal de stock : un renvoi ne passe JAMAIS en négatif, même pour un produit « vente sans stock autorisée » ; un
  produit désactivé peut être renvoyé (régularisation).
- **Dette fournisseur** : « Reçu » est désormais NET des retours — fiche et liste (`SuppliersService`), accueil,
  rappels DETTE_FOURNISSEUR par commande.
- App : fiche fournisseur → « Retour de marchandise » (produit, quantité, lieu, motif ; « Imprimer le bon » à la
  suite) et « Retours de marchandise » (liste).
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **151 unit** · **616 e2e** (+ `supplier-returns.e2e` : 5
  — stock, dette au prorata exact, RF, PDF, liste, audit ; borne du reçu ; produit jamais reçu ; jamais négatif en
  « vente sans stock » ; rejeu ; droits) ; contre-épreuves (borne du reçu ; garde anti-négatif) → échecs ; app
  `flutter analyze` propre · **+455 ~46**.
- Non fait : réimprimer un bon RF depuis la liste (à la création seulement).

**Audits 21l (`reviewer` + `security-reviewer`, 2026-09-28) — corrections appliquées** (les deux : « non conforme »,
aucune faille élevée) :
- **Ticket avec retour ne se facture plus** (409 ; bouton « Émettre la facture » et « Annuler » masqués) : la
  facture aurait porté une TVA sur de la marchandise rendue, sans avoir en face (règle 11).
- **Contre-passation bornée** : un règlement d'une vente déjà remboursée en espèces ne se contre-passe plus si
  l'encaissé réel de la vente passerait sous 0 (les espèces sortaient deux fois). Calcul « encaissé réel / reste
  dû » en UN endroit (`SaleReturnsService.cashKept`), utilisé par le retour et la contre-passation.
- **Verrous Vente → Client** aussi dans le règlement rattaché à une vente et la contre-passation (même ordre que
  retour et annulation : plus d'interblocage possible avec un retour simultané).
- **Retour fournisseur valorisé par lots** (`valueReturn`, testé à part) : chaque unité vaut ce que SA réception
  avait ajouté à la dette, des plus récentes aux plus anciennes, arrondi cumulé par lot (Σ renvoyé = Σ reçu au
  centime, plus de reliquat 0,01 DA) — avant : tout au dernier prix.
- Retour fournisseur : lieu MAGASIN/DÉPÔT seulement (ni TRANSIT, ni inconnu → 422 au lieu de 500) ; la commande
  citée doit avoir livré chaque produit renvoyé ; rejeu comparé aussi sur lieu, commande, motif (client : motif) ;
  audit avec lignes, lieu, caisse ; PDF limité à 30/min ; fichier découpé (`dto/`, `.service.ts`,
  `.controller.ts`) selon CONVENTIONS.
- Retour client : arrondi CUMULÉ (jamais de HT/TVA négatif sur un petit dernier retour) ; un seul instant pour
  l'année des numéros RC/AV et la date du retour.
- Historique des règlements : l'avoir est affiché « hors caisse » et n'offre plus « Contre-passer »
  (`saleReturnId` exposé).
- **Preuve (2026-09-28)** : e2e `sale-returns` 9 (+3 : montant indivisible exact, ticket avec retour non
  facturable, contre-passation après remboursement), `supplier-returns` 8 (+3 : lots à prix différents, lieu /
  commande, rejeu), unit `valueReturn` 3 ; contre-épreuves (4 gardes : facture, contre-passation, lieu, commande)
  → échecs ; app `flutter analyze` propre · **+455 ~46**.
- ⚠️ **Décisions MEDMEDBEN** : (1) **remboursement mixte** (une vente payée 600 sur 1 000, article rendu en entier :
  refusé aujourd'hui en espèces comme en dette) ; (2) une vente soldée par un **acompte général** (règlement sans
  vente) ne peut plus rien rembourser ; (3) valorisation des retours fournisseur « plus récentes réceptions
  d'abord » à confirmer ; (4) rapports : remise brute non nette des retours, rapport des achats non net des
  retours fournisseur.
- Non fait (mineur, noté) : retour fournisseur rendu en `Map` côté app (pas de modèle Freezed) ; l'app n'envoie
  pas `purchaseOrderId` (facultatif).

**21m (partie 1) — Modification d'un devis brouillon (livré)** : `PATCH /quotes/:id` (auteur ou ADMIN ; BROUILLON
seulement, 409 sinon ; re-tarifé par `SalesService.priceCart` : plancher du coût, remise réservée ; audit UPDATE
avec prix modifiés).
- App : Devis → « Modifier (dans le panier de la vente) » sur un brouillon : ses lignes, son client, ses prix
  modifiés et remises reviennent dans le panier de la Vente (confirmation si le panier n'est pas vide) ; l'écran
  Vente affiche « Modification du devis … » et propose « Mettre à jour le devis … » au lieu d'« Encaisser » ;
  « Vider le panier » abandonne. Un prix de ligne égal au tarif du client redevient « au tarif ».
- **Preuve (2026-09-28)** : backend lint 0 · `tsc` propre · **154 unit** · **623 e2e** (`quotes` +1 : auteur,
  admin, autre vendeur 403, magasinier 403, sous le coût 422, remise vendeur 403, envoyé 409, 2 audits, stock
  intact) ; app `flutter analyze` propre ; `quotes_screen_test` 9 (+2 : panier chargé puis mise à jour ; seul un
  brouillon propose « Modifier ») ; suite complète **+457 ~46**.
- Limite : le client d'un devis est retrouvé par la recherche clients (nom, 50 résultats) ; client inactif ou
  introuvable → modification refusée à l'écran (message).
- **Audits (`reviewer` + `security-reviewer`, 2026-09-28) — appliqués** : sécurité conforme (2 mineurs) ; revue :
  1 important. Corrigé : (1) la remise que l'admin a accordée sur un produit se REPREND telle quelle par l'auteur
  (sinon un vendeur ne pouvait plus corriger un brouillon remisé ; une autre remise reste 403) ; (2) brouillon
  EXPIRÉ → 409 `QUOTE_EXPIRED` (comme l'envoi) ; (3) « Modifier » proposé seulement à l'auteur ou à l'admin
  (`QuotesScreen` reçoit l'utilisateur) ; (4) audit : lignes, client et validité d'avant/après ; (5) verrou
  commun `lock()`, lignes via `lineRows()` ; (6) `customerId: null` (devis comptoir) déclaré nullable et testé.
  Preuves : e2e `quotes` 24 (+1 : remise reprise / autre remise 403, expiré 409, comptoir) ; contre-épreuves
  (remise reprise, expiré) → échecs ; app `quotes_screen_test` 10 (+1 : brouillon d'un collègue sans « Modifier »).
- Comportement assumé : un prix de ligne différent du tarif actuel (tarif changé depuis) reste le prix PROMIS,
  tracé comme prix modifié.

**21m (partie 2) — Indicateurs fournisseur (livré et audité)** : `GET /suppliers/:id/stats` (ADMIN|MAGASINIER
+ `supplier.read`, mêmes gardes que la fiche ; 30/min) — lu des RÉCEPTIONS, datées par `receivedAt` (heure réelle,
hors-ligne compris — la même référence que le « dernier prix » de la règle 5) : produits distincts reçus ;
livraisons à l'heure (réceptions de commandes datées reçues au plus tard le jour prévu ACTUEL, heure d'Alger) ; par
produit (100 plus récents) : premier, précédent et dernier prix HT, nombre de BONS (un produit sur deux lignes d'un
bon = une réception). Total acheté = `receivedAmount` de la fiche (reçu net des retours), désormais lu par l'app.
- App : fiche fournisseur → « Indicateurs » (total acheté, produits fournis, % à l'heure, prix par produit avec
  évolution « (+4,5 %) » ; rien sous 0,05 %).
- Audits : sécurité conforme (ajout `@Throttle`) ; revue : 1 important corrigé (`createdAt` → `receivedAt`) + compte
  des bons, relais inutile, « -0,0 % ». Contre-épreuves (ordre `receivedAt`, jour d'Alger 23 h 30 UTC, bon en double)
  → échecs. Preuves complètes : lint 0 · `tsc` · **156 unit** · **628 e2e** ; app analyze propre · **+463 ~46**.
- Limite assumée : la ponctualité compare à la date prévue ACTUELLE (une commande replanifiée avant réception est
  « à l'heure ») — à trancher par MEDMEDBEN.
- ponytail : lignes de réception du fournisseur lues en mémoire (quelques milliers) ; agréger en SQL au-delà.

**21m (partie 3) — Graphique de l'accueil (livré et audité)** : `DashboardSalesDto.last7Days` — CA TTC net
des retours des 7 derniers jours d'Alger (aujourd'hui en dernier, jours sans vente à 0), MÊME cloisonnement que le
CA du jour (le vendeur : les siennes). App : « Ventes des 7 derniers jours », barres en widgets simples (aucune
bibliothèque), montant en infobulle et lu par le lecteur d'écran barre par barre ; jour négatif = barre vide.
- Audits : sécurité conforme ; revue OK. Appliqué : retours déduits jour par jour ET cloisonnés testés (contre-
  épreuves : filtre vendeur des retours, soustraction → échecs) ; jour négatif en couleur d'erreur ; barre du jour
  par index ; libellé « JJ/MM » sans `substring` ; chaque barre = un nœud du lecteur d'écran (`container`).
- Preuves : e2e `dashboard` 13 (7 jours, aujourd'hui en dernier, vente d'hier comptée, collègues exclus, retours
  nets et cloisonnés ; rôle retiré → 0 partout) ; app `home_screen_test` +1.
- **Preuves complètes 21m (2026-09-28)** : backend lint 0 · `tsc` propre · **154 unit** · **625 e2e** (+1 dashboard
  ensuite : 13/13) ; app `flutter analyze` propre · **+461 ~46** (puis `home_screen_test` 9/9 après les mineurs).

**21n (partie 1) — Relevé de compte client et fournisseur (livré et audité)** : `GET /customers/:id/statement`
(ADMIN + `customer.read` — tout le CA du client) et `GET /suppliers/:id/statement` (ADMIN|MAGASINIER +
`supplier.read`), `?format=pdf|xlsx|csv`, droits relus en base, débit des exports. Modèle commun
`common/export/statement.ts` (mise en forme seulement, via l'utilitaire d'export unique) : date, pièce, libellé,
débit, crédit, solde courant. Mouvements lus des MÊMES composantes que la dette : le dernier solde EST la dette
(client : ventes validées TTC / payé comptant, règlements, avoirs, contre-passations ; fournisseur : reprise,
réceptions, retours, paiements, contre-passations). Taille vérifiée (comptes) AVANT lecture ; nom de fichier avec
le nom du tiers, assaini.
- App : fiche client (admin) et fiche fournisseur → « Relevé de compte (PDF) », enregistré sur le poste.
- Audits : sécurité conforme (2 mineurs corrigés : taille avant lecture, matrice) ; revue : 3 importants corrigés
  (preuves, test des signes fournisseur, matrice) + libellés accentués, motif des contre-passations fournisseur,
  commentaire déplacé. Contre-épreuves (règlements retirés, route ouverte au vendeur, signe de la reprise, signe
  des paiements) → échecs. Preuves complètes : lint 0 · `tsc` · **156 unit** · **628 e2e** ; app analyze propre · **+463 ~46**.
- Non fait (noté) : numéro d'avoir dans la colonne Pièce (il est dans le libellé) ; retour remboursé en espèces
  absent du relevé client (net nul) ; relevé > 2 000 lignes : PDF refusé, l'app ne propose que le PDF (Excel par
  l'API) ; pas de filtre de période ; pas de test widget de l'action côté client (droit testé).

**Décisions MEDMEDBEN (2026-09-28) — suivi des chèques** (remplacent « espèces uniquement » du 2026-09-15 pour les
chèques) : chèques CLIENTS reçus ET chèques FOURNISSEURS émis ; un chèque client réduit la dette DÈS la remise
(rejeté par la banque → la dette revient par contre-passation + alerte) ; le vendeur saisit, l'ADMIN statue
(encaissé / rejeté).

**21n (partie 2) — Suivi des chèques (livré et audité)** — migrations ADDITIVES par `db-migrator` :
`20260928192417_cheque_tracking` (enum `ChequeStatus`, n° / banque / échéance / statut / décision sur
`CustomerPayment` et `SupplierPayment`) et `20260928192635_notification_cheque_rejete` (`CHEQUE_REJETE`).
- Règlement client par chèque (`POST /payments/customer` + `cheque`) : aucune caisse, dette réduite dès la remise,
  « en portefeuille » ; `cashSessionId` refusé. Paiement fournisseur par chèque (`fromCash: false`), idem.
- `GET /cheques?status=` et `POST /cheques/{customer,supplier}/:id/status` (ADMIN + les deux droits de paiement) :
  ENCAISSE (rien ne bouge) ou REJETE (contre-passation : la dette revient ; alerte `CHEQUE_REJETE` à l'admin et au
  vendeur qui l'a reçu). Même décision renvoyée → état actuel ; autre → 409. Contre-passation manuelle d'un chèque :
  sans caisse ; ensuite il ne se traite plus. Routes au contrat d'argent.
- App : fiche client « Encaisser un chèque », fiche fournisseur « Payer par chèque » (dialogue commun : montant,
  n°, banque, échéance JJ/MM/AAAA), écran « Chèques » (ADMIN) avec filtre et décision ; menu d'actions fournisseur
  rendu défilable (il débordait).
- Preuves : e2e `cheques` 7 ; contrat d'argent ; contre-épreuves (caisse exigée, décision renvoyée, contre-passation
  sans caisse, chèque en caisse fournisseur, alerte au vendeur) → échecs ; app `cheques_screen_test` 4 +
  `suppliers_screen_test` +1.

- **Audits (2026-09-28) — appliqués** : sécurité (2 importants) + revue (3 importants). Corrigé : `cheque: []`
  refusé (`@IsObject`, sinon chèque fantôme sans n°) ; jamais d'espèces rendues sur un retour contre un chèque PAS
  encore encaissé (`cashKept.pendingCheques`) ; un chèque ENCAISSÉ ne se contre-passe plus (la dette reviendrait
  sur de l'argent en banque) ; `method: CHEQUE` sans chèque (ou chèque sous une autre méthode) refusé ; rejeu
  comparé sur le chèque SUIVI et son n° ; portefeuille : chèques contre-passés à la main exclus partout, historique
  du plus récent ; une seule alerte par personne ; synchro hors-ligne : chèque refusé explicitement (en ligne
  seulement) ; échéance au sélecteur de date. Tests : e2e `cheques` 8, `sale-returns` +1. Preuves complètes : lint 0 · `tsc` · **156 unit** · **637 e2e** ; app analyze propre · **+467 ~46**.
- Noté (non bloquant) : la décision ENCAISSE ne conserve pas sa clé (renvoi = état actuel, admin seul).
- ⚠️ **À confirmer (MEDMEDBEN)** : un chèque saisi par un vendeur libère AUSSI le plafond de crédit du client dès la
  remise (conséquence de « dette réduite dès la remise ») ; aucune alerte à l'admin à la saisie (il voit le
  portefeuille).

**21n (partie 3) — Historique des prix de vente (livré et audité)** : `GET /products/:id/price-history`
(3 rôles + `product.read` + `price.read`, mêmes lecteurs que les prix) — lu de l'AUDIT des tarifs que
`setPriceInTx` écrit à chaque changement (écran, import) : aucune table de plus. Le plus récent d'abord (200) ;
l'auteur n'est renvoyé qu'à l'ADMIN (donnée d'audit).
- App : fiche produit → « Historique des prix » (ancien → nouveau prix par tarif, date ; auteur pour l'admin).
- Preuves : e2e `catalog` (ordre, premier prix, auteur admin seulement, 404) ; app `catalog_screen_test` +1 (écran
  de test agrandi : le bouton ajouté poussait le champ du coût hors de la liste construite).
- Audits : sécurité conforme, revue OK. Appliqué : rôle ADMIN relu en base pour l'auteur (`@RequireFreshAccess`),
  entrée d'audit malformée ignorée (jamais 500), ordre stable (id uuid v7), commentaire photo remis à sa place,
  titre vide neutre (« Rien à afficher »), section dédiée dans permissions.md. Contre-épreuve (auteur montré à
  tous) → échec. Preuves complètes : lint 0 · `tsc` · **156 unit** · **637 e2e** ; app analyze propre ·
  **+468 ~46**.

**Décision MEDMEDBEN (2026-09-29) — chèques** : option ajoutée par lui (non demandée par le client) : on la laisse
TELLE QUELLE ; ses deux questions (plafond de crédit libéré dès la remise, alerte à la saisie) sont ABANDONNÉES.

### P2 n°22 — Commande fournisseur préparée automatiquement (livré et audité)
Spec §28 (sans IA) : le système prépare, l'utilisateur vérifie, l'admin confirme.
- `POST /replenishment/orders` (ADMIN|MAGASINIER + `purchase.create`, mêmes gardes que la commande ; 10/min) :
  lignes retenues (produit, quantité) → une commande **BROUILLON** par fournisseur principal ACTIF, au dernier prix
  d'achat (0 s'il est inconnu : à compléter), par `PurchaseOrdersService.create` (validations, numérotation,
  audit) ; produits sans fournisseur (ou fournisseur désactivé) rendus dans `withoutSupplier`.
- `GET /purchase-orders/:id/message` : message à modèle FIXE (« Bonjour …, Nous souhaitons commander : - Q unité de
  PRODUIT (réf.) … Merci de confirmer. Commande BC-… ») + e-mail et téléphone du fournisseur. Aucune intégration
  d'envoi (spec : « si intégration ») : l'app le COPIE pour l'e-mail ou WhatsApp.
- App : réapprovisionnement → « Préparer les commandes » (quantités affichées, ajustées comprises ; confirmation ;
  ouvre Achats) ; commande → « Message au fournisseur » (texte sélectionnable, « Copier le message »). En-tête du
  réapprovisionnement passé en `Wrap` (le bouton débordait sur mobile).
- Preuves : e2e `prepare-orders` 3 ; app `replenishment_screen_test` +1, `purchases_screen_test` +1.
- ponytail : brouillons créés un par un (un échec n'annule pas les précédents : ce ne sont que des brouillons,
  annulables par l'admin ; l'app invite alors à vérifier Achats) ; pas de clé d'idempotence (le bouton est bloqué
  pendant l'appel ; une réponse perdue + nouvel essai ferait des doublons).
- **Audits (2026-09-29) — appliqués** : revue 2 importants — seule la PAGE affichée partait (la confirmation dit
  maintenant « N affichés sur X à racheter ») ; un champ VIDÉ reprenait la proposition en silence et « 0 »
  bloquait tout (vide = 0, les lignes à 0 sont écartées). Sécurité conforme (mineurs). Aussi : message refusé pour
  une commande annulée / reçue / clôturée (409) ; 20 fournisseurs au plus par préparation ; nombre de lignes à
  prix 0 signalé (`unpricedLines`) ; quantités du message formatées par Decimal ; commentaires remis en place.
  Contre-épreuves (statut du message, champ vidé) → échecs. Preuves complètes : lint 0 · `tsc` · **156 unit** ·
  **640 e2e** ; app analyze propre · **+470 ~46**.
- ⚠️ **À valider (MEDMEDBEN)** : le modèle de message est ÉTENDU à plusieurs produits (liste, unité, référence, n°
  de commande) — la spec n'en donne qu'un par phrase ; le message est proposé aussi pour un BROUILLON (comme le PDF,
  qui porte le tampon « BROUILLON ») : faut-il le réserver aux commandes envoyées / confirmées ? ; une commande
  confirmée avec un prix à 0 fausse les marges (signalé à la préparation, pas bloqué).

### P2 n°23 — Contact clients ciblé (livré et audité)
Spec §28 : pour un nouveau produit, les clients qui ont acheté une catégorie similaire ; message par modèle validé
avant envoi.
- `GET /products/:id/prospects` (ADMIN + `product.read` + `customer.read`, droits relus en base, 30/min — la liste
  révèle ce que chaque client achète) : clients ACTIFS ayant une vente validée dans la catégorie du produit ou une
  catégorie de la même famille (racine + sous-catégories), du plus fidèle (nombre de ventes) au plus récent, 100 au plus ; chacun
  avec un message à modèle FIXE à son nom (« Bonjour X, Nous venons de recevoir un nouveau produit : … Il pourrait
  vous intéresser … » + nom du magasin). Produit sans catégorie → 422.
- App : fiche produit (ADMIN) → « Clients à prévenir » : liste (téléphone, e-mail, achats, dernier achat), message
  dépliable et « Copier le message » par client. L'envoi reste un geste humain (aucune intégration).
- Preuves : e2e `prospects` 2 (catégorie + sœurs, client inactif exclu, ordre, message ; vendeur 403, sans
  catégorie 422, inconnu 404) ; contre-épreuves (clients actifs, catégories sœurs) → échecs ; app
  `catalog_screen_test` +1.
- ponytail : 5 000 ventes les plus récentes lues en mémoire.
- **Audits (2026-09-29) — appliqués** : sécurité conforme ; revue : 1 important — « catégorie similaire » était
  asymétrique (un produit rangé à la RACINE ignorait ses sous-catégories) → toujours la FAMILLE (racine + toutes ses
  sous-catégories). Aussi : clients sans téléphone ni e-mail exclus, sauts de ligne retirés du nom dans le message,
  droit app aligné (+ `product.read`), bouton masqué sans catégorie ; tests : vente comptoir, vente annulée,
  client injoignable, produit à la racine. Contre-épreuves (famille, joignables) → échecs.
- Limite notée : une vente entièrement retournée compte encore comme un achat (acceptable pour un ciblage).
- **Preuves complètes (2026-09-29)** : lint 0 · `tsc` · **156 unit** · **643 e2e** ; app analyze propre · **+471 ~46**.

**Décision MEDMEDBEN (2026-09-29)** : le **scan des factures (P2 n°24, OCR)** RESTE au plan — à faire après n°23.

### P2 n°24 — Scan des factures fournisseur (livré et audité)
Spec §28 : « OCR factures … jamais source de vérité, toujours corrigeable avant validation ».
- `POST /receptions/scan-invoice` (ADMIN|MAGASINIER + `reception.create`, 6/min, JPEG/PNG ≤ 5 Mo vérifiés sur
  le contenu) : **Tesseract** (`tesseract.js`, modèle FRANÇAIS livré avec le serveur — aucun téléchargement,
  fonctionne sans Internet ; moteur créé au 1er scan et gardé) → texte → lignes PROPOSÉES : produit reconnu par
  code-barres / référence (mot exact) sinon par nom contenu (accents ignorés, le plus long gagne) ; quantité et prix
  unitaire HT lus parmi les nombres restants (format français, « q prix total » vérifié par q × prix ≈ total).
  Rien n'est écrit en base.
- App : photo « document » (appareil photo sur mobile, fichier sur desktop ; niveaux de gris ≤ 2 200 px) ;
  **commande** → « Remplir depuis une facture » (lignes des produits reconnus, quantité et prix) ; **réception** →
  « Lire la facture (photo) » (quantités reçues des lignes de la commande) ; bilan « à vérifier » (repris / non
  reconnus). On enregistre ensuite par le chemin habituel et ses contrôles.
- Preuves : unit `invoice-scan.spec` 4 (nombres français, référence, nom accentué, ligne inconnue) ; e2e
  `invoice-scan` 2 — VRAIE reconnaissance sur une image de facture (`test/fixtures/invoice.png`) : produit, 10 ×
  1 200,00 ; vendeur 403 ; non-image 422 ; app `receptions_test` +1, `purchases_screen_test` +1.
- **Audits (2026-09-29) — appliqués** : sécurité — **1 critique** : une image corrompue portant une signature PNG
  faisait TOMBER tout le serveur (tesseract.js relançait l'erreur dans son écouteur) → `errorHandler` ; image
  « bombe » (20 000 × 20 000 dans un petit fichier) refusée AVANT l'OCR (dimensions lues dans l'en-tête, 25 Mpx
  max) ; délai de 60 s et moteur JETÉ puis recréé après toute erreur. Revue — 3 importants : « 5 350,00 1 750,00 »
  était lu comme 5 350 (découpages énumérés, celui que le total confirme gagne ; millions gérés) ; un nom court
  (« Vis ») était reconnu dans « Devis » (mots entiers ; codes ≥ 6 / référence ≥ 3 en mot exact) ; moteur mort
  jamais recréé. Aussi : bilan avec le texte lu, quantités additionnées si un produit revient deux fois, 200
  lignes max, double appui ignoré, photo illisible / caméra refusée signalées, état du produit de test restauré.
  Tests : unit `invoice-scan` 6 + `image-format` 3 ; e2e `invoice-scan` 3 (+ PNG corrompu → 422 puis le serveur lit
  encore, bombe → 422) ; contre-épreuve (sans `errorHandler`) → échec.
- **Preuves complètes (2026-09-29)** : lint 0 · `tsc` · **163 unit** (+2 de `image-format.spec` restaurés après un
  écrasement accidentel : 5/5) · **646 e2e** ; app analyze propre · **+473 ~46**.
- Limites : photo seulement (pas de PDF) ; qualité dépendante de la photo (à plat, nette) ; la lecture se trompe
  parfois — d'où le bilan et la correction avant enregistrement. « Recherche photo » de produit : non faite (hors
  besoin exprimé).

### 🏁 ÉTAT AU 2026-09-29 — PLAN P0 → P2 ENTIÈREMENT CODÉ (P3 retiré)

**Ajout 2026-09-30 (demande MEDMEDBEN) — ouvrir l'app SANS réseau.** Avant : app lancée hors ligne = écran « Serveur injoignable », inutilisable. Maintenant : la fiche du compte (stockage chiffré) ouvre la session si le serveur l'a reconnue il y a ≤ 72 h, puis `/auth/me` revérifie dès qu'il répond (détail + risque accepté : `docs/context.md`, journal 2026-09-29). Code : `app/lib/features/auth/application/auth_controller.dart`, `app/lib/data/local/token_store.dart`. Audits : `reviewer` + `security-reviewer` (2 tours ; 0 bloquant ; 3 importants + 7 mineurs corrigés : horodatage seulement après `/me`, horloge reculée, hoquets 429/408, compte des tokens, courses déconnexion/vérification, purge des documents, 72 h app ouverte). Preuves : `flutter analyze` 0, `flutter test` 502 OK (dont 29 dans `test/auth_offline_start_test.dart`), 12 contre-preuves par mutation toutes tuées. **À tester sur un vrai poste : couper le réseau, relancer l'app.**

**Vérification générale avant VPS (2026-09-29).** Backend : lint OK, `tsc` OK, 166 tests unitaires, 646 e2e (48 suites), `nest build` OK, `npm audit --omit=dev` : 2 « moderate » dans js-yaml de `@nestjs/swagger` (Swagger désactivé en prod, aucune entrée utilisateur : sans impact). App : `flutter analyze` 0, 473 tests. **Répétition de déploiement** : image Docker de prod + PostgreSQL neuf → 27 migrations, seed, admin créé, 21 contrôles API réels OK (auth + mot de passe forcé, refresh, produit, prix, code-barres, étiquettes rouleau/A4, photo, OCR facture, image corrompue refusée, synchro catalogue, Swagger masqué), redémarrage sans perte. **2 bugs trouvés et corrigés** : (1) `Dockerfile` — volume des photos appartenant à root → tout envoi de photo échouait en prod ; (2) `http-exception.filter.ts` — erreurs multer 2.x (« Unexpected file field ») renvoyées en 500 au lieu de 400 (test + contre-preuve). Build Windows toujours bloqué par le prérequis MACHINE ATL (voir BUILD.md), pas par le code.

**Ajout 2026-09-29 (demande MEDMEDBEN) — bouton caméra dans les recherches.** `CameraScanButton` (`app/lib/features/scan/presentation/scan_screen.dart`) : sur téléphone seulement, ouvre la caméra et rend le code lu. Posé dans la recherche Catalogue, Stock, le champ Vente (ajoute au panier comme la douchette) et le champ code-barres de la fiche produit. Aucun changement serveur. Preuves : `flutter analyze` 0 issue, `flutter test` 473 OK. **À tester sur téléphone.** Étiquettes « rayon » (nom, prix, référence, code-barres) : déjà là (P1 n°21b, rouleau thermique 50 × 30 mm ou planche A4) — **format exact à fournir par MEDMEDBEN** (constante `ROLL` dans `backend/src/products/labels.ts`).
Tout est commité et poussé sur `develop` (dernier : `013b782`, P2 n°24). Dernières preuves complètes : backend
lint 0 · `tsc` · 163 unit (+2 restaurés) · 646 e2e ; app analyze propre · +473 ~46. `main` n'a PAS été mergé :
le merge `develop → main` attend l'accord EXPLICITE de MEDMEDBEN.

**Prochaine étape précise** — rien à coder dans le plan ; tout dépend de MEDMEDBEN :
1. **Essais sur téléphone** (APK) : scanner de codes-barres (P1 n°13, jamais essayé sur appareil) et scan de facture
   (P2 n°24, jamais essayé sur une vraie photo) ; aussi un scan dans le conteneur Docker de prod (modèle Tesseract).
2. **Relecture humaine** des écrans ajoutés depuis 21d (historique des ventes → n°24).
3. **Décisions en attente** (blocs ci-dessus) : retours (remboursement mixte, acompte général, ordre des retours
   fournisseur), ponctualité (date prévue actuelle), message au fournisseur (modèle étendu, proposé pour un
   brouillon, prix 0 à la confirmation), recherche photo de produit (n°24, non faite).
4. **Merge `develop → main`** après validation.
Ensuite : corrections issues de ces retours, dans l'ordre où MEDMEDBEN les donne.

### ✅ RETOUR DE TEST HUMAIN — HISTORIQUE DES ACHATS (2026-09-27 · **MEDMEDBEN**)
MEDMEDBEN a testé la version desktop (jusqu'à P1 n°21) : **tout fonctionne, sauf l'historique des achats,
introuvable**. Vérifié : c'était un **vrai manque** de P0 n°5 (« fiches, historique », spec §10-11) — le serveur
filtrait déjà (`GET /purchase-orders?supplierId=`, `GET /sales?customerId=`), mais aucun écran ne l'exposait :
la fiche fournisseur n'avait que « Historique des paiements », la fiche client que « Historique des règlements ».
- **Fiche fournisseur → « Historique des achats »** : ses commandes (numéro, statut, date, lignes, TTC). Proposé
  seulement avec la garde de la liste des commandes (ADMIN|MAGASINIER + `purchase.create`).
- **Fiche client → « Historique des achats »** : ses ventes (n° de facture sinon de ticket, annulée, date,
  articles, reste dû, TTC), 100 dernières. Proposé avec la garde de la liste des ventes (ADMIN|VENDEUR +
  `sale.create`).
- Une seule boîte de lecture partagée (`ui/widgets/history_dialog.dart`). **Aucun changement serveur.**
- ⚠️ **À trancher par MEDMEDBEN** : le serveur limite le VENDEUR à SES propres ventes (règle existante) ; un
  vendeur ne voit donc, dans l'historique d'un client, que les ventes qu'il a faites lui-même. L'admin voit tout.
  Élargir = décision de visibilité (comme les mouvements de stock).
- **Preuve (2026-09-27)** : 2 tests d'écran fournisseur (filtre envoyé au serveur ; option absente sans le droit),
  1 test d'écran client, 1 e2e (`GET /sales?customerId=` : ses ventes, ni plus ni moins) ; backend lint 0 ·
  e2e ventes 36/36 ; app `flutter analyze` propre · **+436 ~46**.

**Prochaine étape précise** : MEDMEDBEN reteste l'historique (fiche fournisseur et fiche client) sur un build
desktop à jour, puis tranche la visibilité vendeur ci-dessus ; reste à tester par un humain : le **mobile**
(P1 n°13 scanner et n°14 écrans mobiles, APK jamais installé). Ensuite **P2 n°22** (`docs/plan.md`).

### ✅ P1 #21c BONS PDF + IMPORT EXCEL/CSV — LIVRÉ ET AUDITÉ (2026-09-27 · **MEDMEDBEN**)
Spec §8quinquies. **Aucune migration.**
- **`GET /purchase-orders/:id/pdf`** — bon de commande à envoyer au fournisseur : le gabarit A4 de la facture et
  du devis (`renderA4Document`), « Fournisseur » à la place de « Client » (`partyLabel`), prix, TVA ventilée,
  tampon pour une commande annulée, brouillon ou clôturée. Garde = celle du détail (ADMIN|MAGASINIER +
  `purchase.create`) ; le vendeur n'a aucun accès aux achats, bon compris (e2e + contre-épreuve).
- **`GET /transfers/:id/pdf`** — bon de transfert / livraison qui voyage avec la marchandise : **aucun prix**,
  quantités demandée / préparée / expédiée / reçue, étapes avec qui et quand, colonne de signature. Réutilise le
  rendu PDF des exports (pas un troisième gabarit). Garde = celle du détail (les trois rôles du flux).
- `storeIdentity()` devenue une fonction (plus une méthode de `SalesService`) : les Achats l'utilisent sans
  dépendre du module Ventes.
- **Défaut vu en relisant le PDF** : la flèche « → » s'imprimait « !' » (absente des polices standard du PDF,
  jeu WinAnsi). Remplacée par « de … vers … ». Même relecture : **mes libellés de statuts de transfert étaient
  devinés** (`PRETE`, `EXPEDIEE`…) au lieu d'être lus dans le schéma — alignés sur l'enum réel.
- **App** : « Imprimer le bon de commande » (Achats) et « Imprimer le bon de transfert » (Transferts), par la même
  boîte d'impression / partage que le ticket.
- ⚠️ **Limite PRÉEXISTANTE découverte, à trancher par MEDMEDBEN** : les polices standard du PDF n'ont **pas
  l'alphabet arabe**. Un nom de client, de produit ou de fournisseur écrit en arabe sort illisible sur TOUS les
  documents (ticket, facture, devis, bons, étiquettes, exports PDF). Corriger = embarquer une police TTF
  (ex. Noto Sans Arabic) dans `common/pdf/` et gérer l'écriture de droite à gauche — un chantier à part.
  Les exports Excel/CSV, eux, gardent l'arabe intact.
- ponytail : la colonne « Signature » du bon de transfert a la hauteur d'une ligne de tableau — suffisant pour un
  paraphe, pas pour une signature complète ; à agrandir si le dépôt le demande.
- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **125 unit** · **565 e2e** (39 suites, un passage) ;
  app `flutter analyze` propre · **+427 ~46**. PDF générés et relus à l'œil.

**Audits de la partie 1** — `reviewer` : **OK** (2 importants, 8 mineurs) ; `security-reviewer` : **CONFORME**
(3 faibles). Appliqués :
- 🟠 **Le bon attribuait la préparation au mauvais membre** : l'expédition RÉÉCRIT `preparedById` avec
  l'expéditeur (vérifié). Sans migration, une seule ligne « Préparé / expédié ».
- 🟠 **« Reçu 0,000 » sur un bon en route** : une étape non franchie laisse désormais sa case VIDE.
- Construction du bon sortie en fonction pure (`transfers/transfer-document.ts`) : un test prouve qu'aucune
  colonne n'est un montant (la relecture à l'œil ne suffisait pas). e2e : 200 imposé, 404 du transfert ajouté.
  Enveloppe `SalesService.storeIdentity` supprimée. Une erreur d'IMPRIMANTE affiche un message au lieu de rien
  (Achats, Transferts, Catalogue, Devis). Non fait, tracé : la note de la commande n'est pas imprimée sur le bon
  (elle peut être interne).

**Partie 2 — import Excel/CSV (2026-09-27)**
- **`POST /imports/{products,customers,suppliers}?dryRun=`** (fichier `file`) et
  **`GET /imports/{…}/template?format=xlsx|csv`**. **ADMIN seul** + le droit d'écriture de ce qu'on importe
  (produits : `product.write` ET `price.manage`). Par défaut **à blanc**.
- Lecture par `exceljs` (`common/export/import.ts`, la bibliothèque des exports dans l'autre sens) : Excel ou
  CSV `;`/`,` ; la ligne d'en-tête est CHERCHÉE, donc un modèle téléchargé — ou un export — se réimporte tel
  quel ; une formule n'est jamais évaluée (seul son résultat enregistré est lu). Montants « 1 725,50 » →
  centimes par arithmétique sur le TEXTE (règle 4).
- **À blanc** : toutes les lignes vérifiées, TOUTES les erreurs rendues avec leur ligne, rien d'écrit.
  **Appliqué** : même vérification puis création **d'un bloc** (règle 3) ; une ligne refusée pendant l'écriture
  annule tout le fichier et le message nomme la ligne.
- **Aucune règle réécrite** : chaque ligne passe par le DTO de création ET par le cœur `…InTx` extrait des
  routes unitaires (`ProductsService.createInTx`/`setPriceInTx`, `CustomersService.createInTx`,
  `SuppliersService.createInTx`) — mêmes contrôles, même audit, code-barres interne, **stock initial par le
  journal** (`AJUSTEMENT_INVENTAIRE`).
- **Création seulement, jamais de mise à jour.** Doublons refusés (référence et code-barres des produits, nom des
  clients et fournisseurs), dans le fichier comme en base, et **recontrôlés sous un verrou** au moment d'écrire
  : un fichier renvoyé ne double rien — c'est l'idempotence de la reprise de dette fournisseur (de l'argent).
- Bornes : 2 Mo, 1 000 lignes, `EXPORT_RATE_LIMIT` envois/min (10 par défaut), transaction de 2 min au plus.
- **App** : bouton « Importer » (modèle Excel/CSV, puis fichier) dans Catalogue, Clients et Fournisseurs, pour
  l'admin ; compte rendu ligne par ligne ; « Importer N … » n'est proposé que pour un fichier sans erreur.
  Nouveau paquet **`file_selector`** (officiel flutter.dev ; ses implémentations Windows/Linux/macOS étaient
  déjà présentes via `image_picker`) — seul sélecteur de fichier de l'app.
- **Contre-épreuves** : à blanc qui écrit ; une transaction par ligne (plus de tout ou rien) ; doublons non
  contrôlés ; vendeur autorisé ; bouton sans le droit — les cinq échouent.
- **Défaut trouvé par mon test d'écran** : la roue de chargement tournait derrière le compte rendu.
- **Non fait, tracé** : pas de mise à jour d'une fiche existante par import (création seulement) ; pas de
  stock initial pour un produit DÉJÀ au catalogue (ce serait un ajustement, geste d'inventaire) ; pas de colonne
  « code » client/fournisseur (absente des DTO de création).
- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **134 unit** · **575 e2e** (40 suites, un passage) ·
  `npm audit` 0 ; app `flutter analyze` propre · **+430 ~46**.

**Audits de la partie 2** — `security-reviewer` : **NON CONFORME** (2 élevés) ; `reviewer` : **PAS OK**. Tout
appliqué (chaque affirmation vérifiée avant correction) :
- 🔴 **E1 — fichier creux = mémoire épuisée** : une seule cellule en A1048576 faisait parcourir un million de
  lignes. 🔴 **E2 — bombe ZIP** : un .xlsx de 2 Mo peut se décompresser en gigaoctets. La lecture tourne
  désormais dans un **worker** (`worker_threads`) borné à **256 Mo et 15 s**, tué au-delà (refus 422 lisible) ;
  seules les lignes EXISTANTES sont parcourues (`eachRow`), au plus 20 + 1 000 + 1. Éprouvé : fichier creux lu en
  < 1 s (test) ; bombe de 5,9 Mo (≈ 200 Mo de XML) refusée en 2 s, tas du serveur inchangé (essai manuel).
- 🟠 **CSV : zéros de tête perdus** (reproduit : `0550123456` → `550123456`, code fabricant `0…` idem) : tout CSV
  est lu en TEXTE (`map`). 🟠 **CSV Windows-1252** (celui d'Excel sous Windows) : accents cassés → UTF-8 strict,
  sinon Windows-1252.
- 🟠 **Cellule en erreur (#N/A) ou formule jamais calculée** : lue comme vide, donc importée sans la valeur → la
  ligne est désormais EN ERREUR, colonne nommée.
- 🟠 **Prix sans borne** (> 20 M DA → 500 à l'écriture) : chaque prix passe par `SetProductPriceDto`, à blanc.
- 🟠 **Code-barres à clé fausse / quantité hors bornes découverts seulement à l'écriture** : `normalizeBarcode`
  et le motif de `parseQuantity` (`QUANTITY_PATTERN`, exporté) appliqués dès la vérification à blanc.
- 🟠 **L'import clients posait un plafond de crédit sans `price.manage`** (la route unitaire l'exige) : garde
  ajoutée sur l'import ET son modèle ; test de métadonnées (`export-guards.spec.ts`) ; `docs/permissions.md`.
- 🟠 **Deux imports simultanés** : test ajouté — un 200, un 409, une fiche, UN mouvement de stock. (Honnête : le
  verrou d'écriture produits protège aussi ; ce test prouve le résultat, pas lequel des deux verrous agit.)
- Messages de validation **en français, nommant la colonne** (« Nom : trop court », « Prix Détail HT : trop
  grand ») ; l'instance VALIDÉE est celle créée ; doublons de noms et catégories/unités comparés **sans accents,
  casse ni espaces** ; TVA « 19 % » (cellule Excel au format % = 0,19) reconnue ; stock saisi sans emplacement
  actif → erreur ; `total` = lignes lues (erreurs comprises) ; l'erreur d'écriture garde son **code et statut
  d'origine** (409 reste 409) ; colonnes d'en-tête inconnues **signalées** (`ignored`, montrées dans l'app) ;
  bridage de l'import et des modèles par `EXPORT_RATE_LIMIT` (il était codé en dur à 10 et faisait échouer les
  e2e en 429) ; bruit `Promise.resolve` retiré.
- **App** : fichier > 2 Mo refusé sur le poste (rien d'envoyé) ; sélecteur et lecture dans le `try` + message
  générique ; import appliqué avec `receiveTimeout` 150 s, et si la réponse se perd : « l'import a peut-être
  abouti, relancez la vérification » (jamais « échec ») ; stock relu après un import de produits.
- **Contre-épreuves** : sans `map` → zéros perdus (test échoue) ; sans repli Windows-1252 ; formule sans
  résultat acceptée ; doublon sans normalisation des accents ; code-barres non normalisé à blanc ; contrôle de
  taille côté app retiré — les six échouent. L'instance validée n'est pas contre-éprouvable : le lecteur retire
  déjà les espaces de bord (la correction reste, pour que ce qui est validé soit ce qui est créé).
- **Tracé, non corrigé (acceptés par l'audit)** : F4 — pendant un import (jusqu'à 2 min), une création ou pose
  de prix produit en parallèle attend le verrou produits et peut échouer (mise en place ponctuelle, hors heures
  de vente) ; F5 — pas de contrainte d'unicité sur le nom client/fournisseur : une création unitaire simultanée
  à un import peut faire un doublon fonctionnel (sans argent en jeu). ponytail : un worker par envoi (≈ 0,5 s) ;
  bridé par le réglage des exports.
- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **144 unit** · **578 e2e** (40 suites, un
  passage) ; app `flutter analyze` propre · **+433 ~46**.

**Prochaine étape précise** : **P1 est entièrement codée et auditée.** (1) Relecture humaine des écrans par
MEDMEDBEN (il teste l'app desktop) — aucun écran n'a encore été validé par un humain ; corriger ce qu'il remonte
AVANT d'avancer. (2) Puis **P2 n°22** (`docs/plan.md`). Décisions en attente de MEDMEDBEN (rappel) : arabe
absent des PDF ; étiquettes depuis une réception ; visibilité partagée des devis ; valeur du stock au coût ;
multiplicateur de réapprovisionnement ; `reservedQuantity` ignorée par les listes ; partage des exports sur
mobile ; le vendeur voit les mouvements des autres ; le magasinier voit les dettes clients.

### 🚧 P1 #21b ÉTIQUETTES CODE-BARRES — LIVRÉ ET AUDITÉ (2026-09-27 · **MEDMEDBEN**)
Spec §8ter. **Aucune migration.**
- **`POST /products/labels`** → PDF : nom, prix TTC, référence, code-barres. **Planche A4** de 24 (70 × 37 mm)
  ou **rouleau thermique** 50 × 30 mm. Produits actifs ; prix du tarif demandé (défaut : tarif par défaut) ;
  1 à 100 exemplaires par produit, 1 000 au plus. Un produit sans prix au tarif → refus qui le NOMME (une
  étiquette sans prix collée en rayon ferait vendre au hasard).
- **Le prix imprimé est celui encaissé** : `common/money.ts` (`roundMoney`, `taxAmount`) sorti de la vente,
  utilisé par la ligne de vente ET par l'étiquette — une seule règle de TVA.
- **`bwip-js` installé** (seule bibliothèque de codes-barres, `CONVENTIONS.md`) : `barcodePng()` dans
  `common/barcode/`. EAN-13 si la clé est juste (codes internes et fabricants), Code128 sinon. `npm audit` 0.
- Libellés d'unité (« m », « pce ») déplacés dans `common/pdf/pdf.ts` : ticket, facture, devis et étiquette.
- **App** : bouton **« Étiquettes »** du Catalogue = la liste AFFICHÉE (recherche + catégorie) → support et
  exemplaires → impression / partage. « Sélection multiple » de la spec couverte par le filtre, sans mode de
  sélection à construire. Au-delà de 200 produits affichés : demande de filtrer. `guardBytes()`
  (`core/file_export.dart`) partagé : un refus métier reçu en octets s'affiche lisiblement.
- **Rendu vérifié à l'œil** (PDF générés et relus) : prix TTC juste (145,00 HT + 19 % = 172,55 DA / m),
  désignation longue coupée proprement, code interne en EAN-13, code fabricant non numérique en Code128.
- **Contre-épreuves** : `price.read` retiré de la garde ; produit sans prix accepté ; produit désactivé
  accepté ; EAN-13 forcé ; bouton sans le droit — les cinq échouent.
- ponytail : un seul gabarit A4 et un seul rouleau ; la planche est « sans marge » — si l'imprimante de bureau
  rogne les bords, c'est un réglage à ajouter, pas un défaut de code.
- **Aucune étiquette réellement imprimée ni scannée** : à faire en magasin (imprimante, douchette).
- **Preuve (2026-09-27)** : backend lint 0 · `tsc` propre · **123 unit** · **559 e2e** (38 suites, un passage) ·
  `npm audit` 0 ; app `flutter analyze` propre · **+424 ~46**.

**Corrections des deux audits (2026-09-27)** — `reviewer` : **OK avec réserves** (2 importants, 9 mineurs) ;
`security-reviewer` : **NON CONFORME** (1 moyen). Tout vérifié dans le code ; tout appliqué.
- 🟠 **Déni de service** (sécurité) : pdfkit ne met en cache que les images passées par un CHEMIN, jamais un
  tampon — vérifié dans `node_modules/pdfkit` : 1 000 étiquettes du même produit décodaient et embarquaient
  1 000 fois la même image (~20 s de serveur bloqué, caisse comprise ; 23 Mo). Chaque image est désormais
  ouverte UNE fois par document (`openImage`, `common/pdf/pdf.ts`). Test : 1 000 étiquettes < 200 Ko.
- 🟠 **Codes-barres longs illisibles sans avertissement** (revue, mesures à l'appui) : au-delà de ~20
  caractères en A4, ~15 sur rouleau, la barre la plus fine passe sous 0,25 mm et la douchette ne lit plus.
  Refusé désormais en nommant le produit (et « essayez la planche A4 » sur rouleau). **Mes propres codes de
  test e2e (27 caractères) auraient été illisibles** : raccourcis.
- 🟠 **Le prix du bon tarif n'était prouvé par rien** : e2e qui lit ce qui part au rendu — DÉTAIL 1 725,50,
  GROS 1 428,00 TTC. Contre-épreuve : premier prix au lieu du tarif → échoue.
- Une règle, un endroit : `roundMoney`/`taxAmount` aussi utilisés par les commandes et les réceptions (elles
  avaient leur propre copie, identique) ; la phrase « prix lu = prix payé » corrigée (vrai pour UNE unité : pour
  10 m, la caisse arrondit la TVA de la ligne entière — au plus un demi-centime par unité, comme sur le ticket).
- Mineurs : produit désactivé NOMMÉ dans le refus, et l'app n'envoie que les produits actifs ; symbologie testée
  pour de vrai (`symbology()`) — **mon test supposait qu'un code d'un jeu de test était un EAN valide, il ne
  l'était pas** ; plus d'ellipse sur un prix ; exactement 1 000 étiquettes acceptées ; bornes du dialogue
  testées ; commentaire déplacé remis.
- **Contre-épreuves** : premier prix au lieu du tarif ; image embarquée à chaque étiquette ; contrôle de
  lisibilité retiré — les trois échouent.
- **Preuve (après corrections)** : backend lint 0 · `tsc` propre · **125 unit** · **562 e2e** (38 suites, un
  passage) · `npm audit` 0 ; app `flutter analyze` propre · **+425 ~46**.

**À trancher par MEDMEDBEN (revue)** : la « sélection multiple » de la spec est couverte par « la liste
affichée » (recherche + catégorie, un même nombre d'exemplaires). Une vraie réassort mélange des catégories et
des quantités : la suite naturelle serait **« étiquettes d'une réception »** (quantités reçues), plutôt qu'un
mode de sélection. `priceTierId` existe côté serveur mais l'app imprime toujours le tarif par défaut.

**Prochaine étape précise** : P1 **n°21c** — bons PDF (bon de livraison / transfert, bon de commande fournisseur)
par le gabarit A4 commun (`renderA4Document`), puis **import Excel/CSV** (produits, clients, fournisseurs, stock
initial) par `exceljs`. Commencer par vérifier ce que `transfers/` et `purchases/` exposent déjà.

### 🚧 P1 #21a DEVIS — LIVRÉ ET AUDITÉ (2026-09-26 · **MEDMEDBEN**)
Spec §8quater. **Aucune migration** : `Quote`, `QuoteLine`, `QuoteStatus`, `Sale.quoteId` et `DocumentType.DEVIS`
existaient depuis la Phase 0 — vérifié avant d'appeler `db-migrator`.
- **Une règle de prix, un endroit** : `SalesService.priceCart()` extrait de la vente (tarif du client, plancher du
  coût, remise réservée à l'admin) et utilisé par le devis. **Un gabarit A4** (`renderA4Document`) pour la facture
  ET le devis ; `storeIdentity()` partagé (le devis s'imprime sans les mentions légales, pas la facture).
- **`POST /quotes`**, liste/filtre par statut, détail, PDF, `send`/`accept`/`refuse`, **`POST /quotes/:id/convert`**.
  Garde de la vente (ADMIN|VENDEUR + `sale.create`), aucune permission nouvelle.
- **Aucun mouvement de stock** à la création (e2e : stock et nombre de mouvements inchangés ; un devis peut
  dépasser le stock, il ne réserve rien).
- **`EXPIRE` n'est jamais écrit** : il est LU (validité passée, jour d'Alger) — pas d'ordonnanceur. Filtre SQL
  cohérent. Un devis expiré ne s'accepte ni ne se convertit (`QUOTE_EXPIRED`).
- **Conversion = une vente complète** par le MÊME cœur (`createInTx`) : caisse ouverte, crédit/plafond/échéance,
  anti-stock-négatif, plancher du coût AU JOUR DE LA VENTE ; prix PROMIS repris même si le tarif a monté ; remise
  accordée par l'admin dans le devis reprise pour le vendeur. Devis → `CONVERTI` et `Sale.quoteId` dans la MÊME
  transaction (tout ou rien). Mutation d'argent : ajoutée à `MONEY_ROUTES` (le test « sans clé → 400 » l'a exigé
  de lui-même), renvoi de la même clé = la même vente.
- **App** : « Faire un devis » dans le panier de Vente (même recherche, douchette, prix modifié, client ;
  validité proposée à 30 jours ; panier vidé) ; écran **« Devis »** (filtres, PDF, envoyé/accepté/refusé,
  conversion avec le même encaissement que la vente). `askAmount` sorti de l'écran Vente
  (`ui/widgets/amount_dialog.dart`) pour ne pas le recopier.
- **Défaut trouvé par mon test d'écran** : la conversion lisait l'état de la caisse PENDANT son chargement
  (l'écran Devis ne le surveillait pas) → « Ouvrez la caisse » systématique, caisse ouverte ou non.
- **Contre-épreuves** (garde retirée → échec) : prix promis, passage à CONVERTI, remise du devis, expiration à la
  conversion, statut écrit hors transaction, id stable du devis côté app.
- **Preuve** : backend lint 0 · `tsc` propre · **120 unit** · **547 e2e** (37 suites, un passage) dont **16** de
  devis ; app `flutter analyze` propre · **+421 ~46** dont **6** de devis. **Aucun écran vu par un humain.**
- **À confirmer par MEDMEDBEN** : visibilité PARTAGÉE des devis entre vendeurs (inverse des ventes) — écrit dans
  `docs/permissions.md`.

**Corrections des deux audits (2026-09-26)** — `reviewer` : **PAS OK** (2 bloquants, 2 importants, 6 mineurs) ;
`security-reviewer` : **NON CONFORME** (1 élevé, 1 moyen = la décision de visibilité, 3 faibles). Recoupés et
vérifiés dans le code ; tout appliqué.
- 🔴 **Deux envois SIMULTANÉS de la même conversion** : le second attendait le verrou du devis, lisait CONVERTI et
  répondait une erreur — alors que la vente était faite. Le verrou l'empêchait d'atteindre la contrainte unique que
  `runOnce` sait relire. Il rend maintenant la vente déjà faite. **Contre-épreuve 3/3.**
- 🔴 **Tests de concurrence manquants** (règle 6) : deux clés différentes → UNE vente, le stock sort une fois ;
  même clé en même temps → la même vente aux deux ; clé déjà utilisée pour un autre devis → refusée.
- 🟠 **Un prix baissé passait par le devis sans trace pour l'admin** (règle 13, trouvé par LES DEUX audits) :
  `POST /sales` et la synchro tracent les prix modifiés, la conversion non. Tracé désormais sur le devis (à sa
  création) ET sur la vente issue du devis ; un devis au tarif n'écrit rien.
- 🟠 **Réponse de création perdue → second devis** : le renvoi du même id recevait 409 `CONFLICT`, l'app libérait
  la clé et le clic suivant créait un second devis. Le même compte retrouve maintenant SON devis ; un id pris
  par un autre compte reste refusé.
- Mineurs : un devis expiré ne s'envoie plus (seul « refusé » reste possible, et l'app le propose) ; TVA changée
  entre devis et vente → message qui dit d'établir un nouveau devis ; plafond de crédit réellement éprouvé ;
  mouvement de caisse vérifié à la conversion ; garde du magasinier éprouvée route par route ; clé de conversion
  gardée après une coupure (test app) ; un seul tampon rouge dans les PDF.
- **Preuve (après corrections)** : backend lint 0 · `tsc` propre · **120 unit** · **553 e2e** (37 suites, un passage) dont
  **22** de devis ; app `flutter analyze` propre · **+422 ~46** dont **7** de devis. Aucun écran vu par un humain.

**Prochaine étape précise** : P1 **n°21b Étiquettes code-barres** imprimables (nom, prix, code-barres ; planche A4
et rouleau thermique — spec §8ter, `CONVENTIONS.md` : `bwip-js` dans `common/barcode/`, PDF par `renderPdf`).
Vérifier d'abord ce que `common/barcode/barcode.ts` sait déjà faire.

### 🚧 P1 #21 RAPPORTS VENTES / STOCK / ACHATS — **TRANCHE A** LIVRÉE ET AUDITÉE (2026-09-26 · **MEDMEDBEN**)
Spec §21. **Aucune migration.** Trois lectures de synthèse, **ADMIN seul**, dans `backend/src/reports/`.

⚠️ **CETTE FEATURE N'EST PAS TERMINÉE** : la tranche A (les rapports de lecture) est livrée, prouvée **et
auditée** (voir « Corrections des deux audits » plus bas) ; la **tranche B (exports Excel/CSV et PDF) est en
cours**. Voir « prochaine étape ».

- **`GET /api/reports/sales?from=&to=`** : nombre de ventes, CA HT/TTC, TVA, remises, coût, **marge**, tendance
  par jour, ventilation par catégorie. Ventes **VALIDÉES** seulement.
- **`GET /api/reports/stock`** : valeur du stock au dernier prix d'achat, par emplacement, références, stocks
  faibles, ruptures. **Sans période** — le stock est un état, pas un flux.
- **`GET /api/reports/purchases?from=&to=`** : commandé, reçu, par fournisseur.
- Écran « Activité » (trois cartes, sélecteur de fenêtre), réservé à l'admin.

**Décisions, toutes contre-éprouvées**
1. **`to` est INCLUS** côté utilisateur : la borne interne est le lendemain à 0 h. Sans cela, « du 1er au
   30 septembre » perdait **toutes les ventes du 30**. Contre-épreuve : borne remise à `to` → le test échoue.
2. **La marge vaut `null`, jamais le CA**, quand aucun produit vendu n'a de coût connu. Une marge égale au CA
   est un chiffre faux et flatteur. La marge utilise le **dernier** prix d'achat (règle 5) : elle bouge donc
   quand une réception change le coût — c'est la règle telle qu'écrite, pas un défaut.
3. **ADMIN seul, gardé par le RÔLE** et non par une permission : ces rapports portent CA, marge et valeur du
   stock au coût. Un test vérifie aussi que cette garde **n'a pas fermé les rapports produits** (n°20), qui
   vivent sous le même préfixe `reports/` et restent ouverts aux trois rôles.
4. **Commandé et reçu sont comptés séparément** et ne s'équilibrent pas : une commande de septembre peut être
   reçue en octobre. L'écran le DIT, sinon on cherche l'erreur.
5. **Période bornée à 730 jours**, défaut 30 jours. Sans période, un rapport serait un scan de tout l'historique.

**Deux défauts trouvés par mes propres tests**
- **L'écran plantait à sa première frame** : l'état de chargement des cartes utilisait `AmpereSkeletonList`, qui
  est un `ListView`, imbriqué dans le `ListView` de l'écran → « Vertical viewport was given unbounded height ».
  Remplaçé par un squelette **borné** local à la carte.
- **Une de mes assertions était fausse** : « aucun 0,00 DA à l'écran » — or une TVA nulle ou des achats à zéro
  sur la période SONT des zéros légitimes. Resserrée sur la seule marge, qui était le propos.
- Corrections de schéma en cours de route : `Sale` n'a **pas** de champ de remise (elle est portée par
  `SaleLine.discountAmount`), et `ReceptionLine` n'a **pas** de montant HT (quantité × prix unitaire).

**Preuve (2026-09-26)** : backend `lint:check` **0** · `tsc` propre · **98 unit** · **500 e2e** (35 suites, un
seul passage) dont **19** de rapports d'activité ; app `flutter analyze` propre · **+405 ~46** dont **10** de
rapports d'activité. **Trois contre-épreuves** : borne haute inclusive, marge `null`, garde ADMIN — les trois
échouent quand on retire la garde.

**Corrections des deux audits de la tranche A (2026-09-26, seconde session)**
`reviewer` : **PAS OK**, 1 bloquant, 3 importants, 7 mineurs. `security-reviewer` : **CONFORME**, 3 moyens,
4 faibles. Tout vérifié dans le code avant correction ; tout appliqué sauf ce qui est tracé en dette.
- 🔴 **BLOQUANT — la marge soustrayait un coût PARTIEL d'un CA COMPLET.** Un produit sans coût vendu 1 000 DA à
  côté d'un produit à 10 DA de coût vendu 100 DA donnait « marge 1 090 DA ». Or au démarrage une bonne partie du
  catalogue n'a pas de coût : c'était le cas COURANT. La marge ne porte plus que sur le CA des produits au coût
  connu ; le reste est rendu à part (`uncostedRevenueHt`) et l'écran le dit (« Marge calculée hors X DA de ventes
  sans coût d'achat connu »).
- **Bornes de période en minuit UTC** (01 h à Alger) : la vente de 00 h 30 le 1er sortait du mois, celle du 1er
  du mois suivant y entrait. Bornes désormais en jours civils d'Alger par `startOfLocalDayOf()`
  (`common/document-number.ts`), **seule définition** du projet : la copie privée de `AuditService` (tracée ici
  le 2026-09-23) est supprimée et le journal d'audit l'utilise.
- **Défaut que ni la revue ni l'audit n'avaient vu : la courbe par jour décalait d'une heure dans le MAUVAIS
  sens.** `soldAt` est un `timestamp` SANS fuseau ; `AT TIME ZONE 'Africa/Algiers'` le lit comme une heure
  d'Alger (23 h 30 UTC → 22 h 30 au lieu de 00 h 30 le lendemain). Vérifié en base, puis corrigé en
  `("soldAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Africa/Algiers'`. **À retenir pour tout `$queryRaw` futur.**
- **Coût mémoire** : `saleLine.findMany` (une ligne par ligne de vente, des centaines de milliers sur 730 jours)
  remplacé par un `groupBy` par produit (quelques milliers). `ponytail:` de `stock()` et `purchases()` complétés
  (plafond ET piste d'évolution).
- Période par défaut : **30** jours comme annoncé (elle en faisait 31) ; `from`/`to` n'acceptent plus qu'un
  jour `AAAA-MM-JJ` (une date-heure avec fuseau rendait `days` incohérent).
- Valeur totale du stock sur la quantité **nette** du produit (magasin −2 + dépôt 5 = 3 unités, pas 5).
- Tests renforcés : égalités exactes en fenêtre isolée au lieu de « au moins », séparation magasin/dépôt
  prouvée par emplacement, arrondi d'une quantité décimale (0,333 × 10,01 DA → 333 centimes), jours d'Alger
  (bornes ET courbe), **admin rétrogradé refusé avec le même jeton** (prouve `@RequireFreshAccess`, que rien
  n'éprouvait : le 403 du vendeur venait déjà du jeton), cumul vendeur + magasinier refusé, période invalide sur
  les achats, `iso()` du test en jours d'Alger (il aurait vacillé entre 23 h et minuit UTC).
- Doc : `docs/permissions.md` et `common/permissions.ts` disaient encore « coût d'achat : jamais le vendeur » —
  faux depuis le 2026-09-22.

**Contre-épreuves (garde retirée → test en échec, code restauré à l'identique)** : marge sur le CA complet ;
bornes en minuit UTC ; courbe en une seule conversion de fuseau ; `@RequireFreshAccess` retiré ; total valorisé
sur les emplacements positifs ; mention « ventes sans coût » retirée de l'écran. **Les six échouent.**

**Preuve (2026-09-26, après corrections)** : backend `lint:check` **0** · `tsc` propre · **98 unit** · **507 e2e**
(35 suites, un seul passage) dont **26** de rapports d'activité ; app `flutter analyze` propre · **+407 ~46** dont
**12** de rapports d'activité. **Aucun écran vu par un humain.**

**À trancher par MEDMEDBEN (relevé par l'audit sécurité)** : la **valeur du stock au coût n'est PAS un secret** —
les trois rôles lisent coût (`GET /products`) et quantités (`GET /stock`) depuis la décision du 2026-09-22. Le
rapport de stock reste admin par cohérence d'écran. Soit on l'accepte, soit c'est `cost.read` des rôles
non-admin qu'il faut revoir. Écrit dans `docs/permissions.md`.

**Dette tracée, non faite** : débit bridé par IP et avant authentification (transverse au projet : un poste du
réseau sans compte peut épuiser les 30/min de l'admin) ; consultation des rapports non journalisée (lecture, non
exigée) ; la marge d'une période passée bouge quand une réception change le dernier prix d'achat (règle 5 telle
qu'écrite — l'écran dit « marge au dernier prix d'achat »).

**Tranche B — exports, partie 1 : les trois rapports (2026-09-26)**
- **`backend/src/common/export/export.ts`** = le SEUL écrivain Excel/CSV du projet (`exceljs`, qui écrit aussi le
  CSV) ; le PDF passe par `renderPdf`. Un export n'est qu'une MISE EN FORME d'une lecture existante :
  `renderExport(document, format)` prend des sections `{ colonnes typées, lignes }`, et `collectAll()` relit
  toutes les pages d'une liste paginée EXISTANTE — c'est ce qui fera suivre le cloisonnement aux listes.
  - Types de cellule : `money` (centimes → dinars calculés en ENTIERS pour le CSV), `quantity` (décimale en
    chaîne, jamais un flottant en entrée), `date` (heure d'Alger ; un jour pur `AAAA-MM-JJ` reste tel quel).
  - CSV « à la française » : `;`, virgule décimale, BOM (accents). **Injection de formule neutralisée** : un nom
    commençant par `= + - @` reçoit une apostrophe (contre-éprouvé). Excel : vrais nombres et vraies dates.
  - Plafond `MAX_EXPORT_ROWS` = 10 000 → 400 `EXPORT_TOO_LARGE` (« resserrez le filtre »), jamais une troncature
    silencieuse.
  - `exceljs` tirait `uuid@8` (2 vulnérabilités modérées) → `overrides` `uuid ^11.1.1` : `npm audit` à **0**,
    écriture XLSX/CSV vérifiée.
- **`GET /api/reports/{sales,stock,purchases}/export?format=xlsx|csv|pdf`** (+ période) : **mêmes décorateurs que
  la lecture** (ADMIN, `@RequireFreshAccess`), débit plus serré (10/min). `Content-Disposition: attachment` avec
  un nom daté (`rapport-ventes_2026-09-01_2026-09-30.xlsx`).
- **App** : `core/file_export.dart` (téléchargement, nom annoncé par le serveur réduit à un nom SANS chemin,
  enregistrement dans Téléchargements sans écraser) + `ui/widgets/export_button.dart` (menu Excel/CSV/PDF), posé
  sur les trois cartes d'« Activité » ; il exporte la fenêtre affichée. Une erreur d'un téléchargement en octets
  arrive AUSSI en octets : elle est décodée, sinon `EXPORT_TOO_LARGE` s'afficherait « Erreur inattendue ».
- **Contre-épreuves** : `@RequireFreshAccess` retiré des exports → « admin rétrogradé » échoue ; vendeur ajouté
  au `@Roles` des exports → « un fichier n'ouvre pas plus de portes » échoue ; neutralisation des formules
  retirée → échoue ; décodage de l'erreur en octets retiré → échoue.
- **Un test à moi qui ne tenait pas** : « ventes en Excel » supposait une fenêtre vide, vrai seul, faux dans la
  suite complète (base e2e partagée). Il compare maintenant le fichier au rapport JSON de la même période.
- **Preuve** : backend lint 0 · `tsc` propre · **105 unit** (dont 7 d'export) · **513 e2e** (35 suites, un
  passage) ; app analyze propre · **+412 ~46**. **Aucun fichier ouvert dans un vrai tableur par un humain.**
- Limite connue : sur Android, « Téléchargements » est le dossier propre à l'app (peu visible) ; l'écran est
  ADMIN, pensé pour le poste fixe.

**Tranche B — exports, partie 2 : les listes d'historique (2026-09-26)**
Spec §8quinquies : ventes, stock, mouvements, inventaires, achats, réceptions, clients, fournisseurs, dettes.
- **Recette unique, appliquée aux huit routes** : `GET /<liste>/export?format=…&<mêmes filtres>`, déclarée AVANT
  `:id` (sinon « export » est lu comme un identifiant), avec les `@Roles`/`@RequirePermissions` de la route `GET`
  recopiés ; lignes lues par `collectAll()` sur le `findAll(query, user)` EXISTANT ; document construit dans le
  SERVICE (`exportDocument()`), le contrôleur ne fait que rendre le fichier.
  `/sales/export`, `/customers/export`, `/suppliers/export`, `/stock/export`, `/stock/movements/export`,
  `/inventories/export`, `/purchase-orders/export`, `/receptions/export`.
- **Dettes** = `debtOnly=true` sur clients et fournisseurs (pas de route à part : même garde que la liste).
- **Noms joints** par UN chargeur partagé, `common/export/export-names.ts` (produits, emplacements, membres,
  fournisseurs, clients) — les DTO de liste ne portent que des identifiants.
- **Filtre de période ajouté aux listes ventes, commandes et réceptions** (elles n'en avaient AUCUN : au-delà de
  10 000 lignes, l'export aurait été impossible). Jours civils d'Alger, `to` inclus, par `DayPeriodQueryDto`
  (`common/dto/day-period.dto.ts`) et **`localDayRange()`, désormais la seule définition** : rapports et journal
  d'audit l'utilisent aussi (la borne « +86 400 000 » d'`AuditService` a disparu). Les mouvements et la caisse
  gardent leur contrat existant (INSTANTS ISO, `to` exclu) — non touché.
- **Débit des exports** : UNE constante `EXPORT_THROTTLE` (`EXPORT_RATE_LIMIT`, défaut 10/min/IP/route, dans
  `common/env.ts` et `infra/.env.example`), au lieu de 11 limites en dur.
- **App** : `ExportButton` (infobulle qui dit CE qui est exporté) sur Stock (stock, mouvements 12 mois),
  Vente (ventes 12 mois, si `sale.create`), Clients (clients, dettes), Fournisseurs (fournisseurs, dettes),
  Inventaires, Achats (commandes et réceptions 12 mois, chacun selon sa permission). Pas d'écran d'historique des
  ventes ni de journal global des mouvements dans l'app : l'API accepte toute période, l'écran propose 12 mois.
- **Tests** : suite `test/list-exports.e2e-spec.ts` (16) — **pour CHAQUE rôle, l'export répond le même statut que
  la liste** (8 paires), vendeur limité à SES ventes, période appliquée à la liste ET au fichier, dettes, dépôt
  retiré du fichier quand `stock.read.warehouse` est retiré du rôle ; 2 unitaires `localDayRange`.
- **Contre-épreuves** : export lu avec les droits admin → « SES ventes » échoue ; période ignorée → échoue ;
  stock exporté avec `stock.read.warehouse` forcé → échoue ; `debtOnly` ignoré → échoue ; fournisseurs ouverts
  au vendeur → 2 échecs. **Une contre-épreuve était d'abord NON CONCLUANTE** : ajouter le vendeur au `@Roles` ne
  cassait rien, parce que `@RequirePermissions(SUPPLIER_READ)` le bloque de toute façon — refaite en ouvrant les
  deux.
- **Un faux échec à moi** : 429 dans la suite — la limite d'export en dur était épuisée par les tests
  précédents, et le bridage passe AVANT l'authentification. D'où la constante configurable.
- **Preuve (avant audits)** : backend lint 0 · `tsc` propre · **107 unit** · **529 e2e** (36 suites, un passage) · `npm audit` 0 ;
  app analyze propre · **+414 ~46**. **Aucun fichier ouvert dans un tableur par un humain, aucun bouton vu.**
- Limites connues : sur téléphone, la barre Clients (recherche + 2 exports + « Nouveau client ») est serrée ;
  un export n'embarque pas les LIGNES des ventes, commandes et réceptions (seulement les en-têtes) — à ajouter si
  un comptable le demande.

**Corrections des deux audits de la tranche B (2026-09-26)**
`reviewer` : **PAS OK** (1 bloquant, 4 importants, 9 mineurs). `security-reviewer` : **NON CONFORME** (0 critique,
0 élevé, 3 moyens, 6 faibles). Parité des gardes jugée conforme sur les 11 routes par l'audit sécurité. Tout
vérifié dans le code, tout appliqué sauf ce qui est listé plus bas (dette ou décision).
- 🔴 **BLOQUANT — `collectAll` lisait page par page, hors transaction.** Le stock est trié sur `updatedAt`, que
  chaque vente modifie : une ligne remontait en page 1 déjà lue et disparaissait du fichier, une autre sortait en
  double. Troncature silencieuse — ce que le code prétendait interdire. Désormais **une seule requête** jusqu'au
  plafond (le `@Max(200)` du DTO ne borne que l'écran).
- **Plafond contourné par l'export des inventaires** (les deux audits) : il comptait les inventaires, pas leurs
  lignes. `assertExportable(lines.length)`. ⚠️ **Non éprouvé en e2e** (il faudrait 10 001 lignes en base) ;
  seule la fonction est testée.
- **PDF bloquant** : `MAX_PDF_ROWS = 2 000` (au-delà : « exportez en Excel ») — le rendu pdfkit tient le fil
  principal de Node.
- **Gardes de permission non prouvées** : l'e2e de parité ne voit que les rôles par défaut, qui ont toutes leurs
  permissions. Nouveau `src/common/export/export-guards.spec.ts` : compare, par réflexion, rôles et permissions
  de chaque paire lecture/export (11). **Démonstration faite** : `@RequirePermissions` retiré de l'export
  clients → l'e2e reste VERT, le nouveau test échoue.
- **`@RequireFreshAccess()` sur les 8 exports de listes** (plus strict que la liste, audit sécurité F6b) : un
  admin rétrogradé n'extrait plus toute la base pendant les 15 min de son jeton.
- Mouvements : le vendeur n'obtient pas le détail d'une perte dans le fichier (e2e) ; le fichier dit sa période.
- App : **un seul bouton par écran**, menu qui dit QUOI avant le format (l'infobulle n'existe pas au doigt) ;
  fenêtres ramenées à **30 jours pour les mouvements et 90 jours pour les ventes** (12 mois butaient sur le
  plafond) ; nom de fichier assaini (contrôle, points finaux, `CON`/`NUL`…), non-écrasement testé ; message
  « Enregistré sur ce poste ».
- Une règle, un endroit : `amountText()` (`pdf.ts`) est la seule conversion centimes → dinars (le CSV et
  `formatDA` s'en servent) ; dates d'export par `formatDateTime` ; `periodSlug` unique (rapports compris).
- Mineurs : libellés français des statuts dans les fichiers (`common/export/labels.ts`), jour pur sans heure dans
  Excel, neutralisation CSV élargie (blancs en tête, formes pleine chasse ; l'apostrophe devant `+213…` est le
  prix assumé), commentaire de `findStock` remis à sa place, `ponytail:` sur le filtre `debtOnly` en mémoire,
  e2e de période pour commandes et réceptions.
- **Contre-épreuves** (garde retirée → échec, code restauré) : lecture en une requête, plafond PDF, export des
  mouvements avec `stock.loss` forcé, période des commandes ignorée, permission retirée d'un export, nom réservé,
  non-écrasement. **Une des miennes n'avait rien retiré** (substitution sans effet, test vert pour rien) : refaite.

**Preuve (2026-09-26, après corrections)** : backend lint 0 · `tsc` propre · **120 unit** · **531 e2e** (36 suites,
un seul passage) · `npm audit` 0 ; app `flutter analyze` propre · **+415 ~46**. Aucun fichier ouvert dans un
tableur, aucun bouton vu par un humain.

**Reste, tracé — à décider par MEDMEDBEN**
- **Mobile** : sur Android, « Téléchargements » est le dossier PRIVÉ de l'app (invisible depuis Android 11) ;
  sur iOS, les documents de l'app. L'export y est donc peu utile. Le corriger = « partager / ouvrir » après
  téléchargement, donc probablement **un paquet de plus** (`share_plus`), alors que `CONVENTIONS.md` limite l'app à
  `printing` pour les PDF. Décision à prendre.
- **Le vendeur voit dans l'export des mouvements les sorties des ventes des autres vendeurs**, avec leur nom — la
  LISTE le montre déjà ainsi (préexistant, pas une régression) ; `/sales` le limite pourtant à ses ventes.
- Le magasinier exporte les dettes clients parce que la liste les lui montre (écart (1) du n°15, déjà en attente).

**Dette assumée** : débit compté par IP et avant authentification (transverse) ; aucune trace d'audit des
extractions en masse (il faudrait une action `EXPORT`, donc une migration) ; les exports n'embarquent pas les
lignes des ventes/commandes/réceptions (mais les chargent : `SALE_INCLUDE`) ; les mouvements gardent leur
période en INSTANTS (contrat existant).

**PROCHAINE ÉTAPE PRÉCISE**
1. Faire relire par MEDMEDBEN les décisions ci-dessus (mobile, mouvements du vendeur).
2. Puis **P1 n°21a Devis** (`docs/plan.md`, spec §8quater) : création, PDF par `renderPdf`, conversion en vente,
   aucun mouvement de stock. `DocumentType.DEVIS` existe déjà dans `nextDocumentNumber` — vérifier le schéma
   (`Quote`) avant toute migration.

### 🚧 P1 #20 PRODUITS DORMANTS / PRODUITS DEMANDÉS — LIVRÉS (2026-09-26 · **MEDMEDBEN**)
Spec §20. Deux questions opposées dans un seul écran — « qu'est-ce qui ne part pas ? » et « qu'est-ce qu'on me
réclame ? ». **Aucune migration** : tout se déduit de `Sale`/`SaleLine`, `StockMovement` et `TransferLine`.

- **`GET /api/reports/dormant-products`** : produits qui ont du stock et ne se vendent plus, classés par
  **valeur immobilisée** décroissante, avec le total. Seuil configurable (`days`, 7 à 730, défaut 120).
- **`GET /api/reports/product-demand`** : trois classements de 10 — les plus vendus, les plus demandés au dépôt,
  et **les demandés NON servis**.
- Écran « Rapports » à deux onglets, branché sur `product.read`.

**Trois décisions, toutes contre-éprouvées**
1. **« Sans mouvement » est lu comme « sans VENTE VALIDÉE ».** Une réception ne remet PAS l'horloge à zéro :
   racheter un produit qui ne part pas est précisément le problème cherché, et faire repartir le compteur à
   l'achat le cacherait. C'est une **réinterprétation assumée** du mot « mouvement » de la spec.
2. **La demande non servie se déduit de l'écart `requestedQuantity − preparedQuantity`** des transferts,
   bornée à ceux **réellement préparés** : sur une demande en attente, `preparedQuantity` vaut 0 et l'écart
   serait la demande entière — on lirait « rupture » là où rien n'a encore été fait. Aucune table ajoutée pour
   mesurer ce que la spec appelle « demandés mais indisponibles ».
3. **Seuls les produits QUI ONT du stock** remontent chez les dormants : un dormant sans stock ne coûte rien, et
   les trois usages de la spec (promotion, transfert, analyse) supposent de la marchandise.

**La fuite que j'ai trouvée avant les audits, et qu'ils ont confirmée comme leur point le plus grave**
Le **chiffre d'affaires par produit** était rendu à tout porteur de `product.read`. Or le tableau de bord ne
montre à un vendeur que **SES** ventes, et aucun CA au magasinier. Ce rapport contournait les deux
cloisonnements d'un coup. Le CA est désormais **réservé à l'ADMIN** (`null` sinon, jamais zéro) ; les quantités
restent visibles. J'ai vérifié moi-même comment le n°15 cloisonne avant de conclure.

**Corrections des deux audits**
- **Deux agrégations NON BORNÉES de `StockMovement` à chaque appel** (audit sécurité, moyen) : c'était un scan
  complet d'un journal qui ne cesse de grossir, sans index sur `type`. Réécrit : une requête bornée à la date de
  coupure donne les produits **non** dormants, et les dates exactes ne sont lues que pour les **retenus**.
- **Une vente ANNULÉE comptait comme une vente** (revue, important) : l'horloge lisait les mouvements de type
  `VENTE`, que l'annulation ne supprime pas (elle pose un `RETOUR_CLIENT` inverse) — le produit sortait de la
  liste pour rien, alors que le rapport de demande filtrait `VALIDEE`. **Les deux moitiés de la feature ne
  disaient pas la même chose du même événement.** L'horloge lit maintenant `Sale`/`SaleLine` VALIDÉES.
- **`lastMovementAt` était calculé et affiché nulle part** (revue, important) : un parcours d'historique complet
  pour du code mort. Il est maintenant **montré**, et seulement quand il diffère de la dernière vente — « reçu
  hier, dernière vente en mars » est exactement ce qui explique la présence du produit dans la liste.
- **Tri non déterministe** (revue, important) : toutes les lignes sans prix d'achat sont à égalité de valeur et
  `findMany` n'avait pas d'`orderBy` — deux pages pouvaient doublonner ou sauter une ligne. Tri secondaire
  stable sur le SKU, plus un `orderBy` en base.
- **Aucun test ne prouvait que la permission SERVEUR mord** (revue, important) : la contre-épreuve portait sur le
  menu Flutter, c'est-à-dire sur l'UI — ce que la règle 1 refuse comme preuve. Les trois rôles portant
  `cost.read`, un 403 était inatteignable avec un compte normal : le test **retire la permission du rôle** en
  base (ce qu'un admin peut faire pour de bon), attend 403, et restaure en `finally`.
- **Permissions cumulatives** ajoutées sur le rapport dormant : `cost.read` et les deux `stock.read.*`.
- **Un retour magasin → dépôt se lisait « demandé au dépôt »** : filtre sur le sens du transfert.
- **La liste tronquée à 50 ne le disait pas** : l'écran annonce « 50 sur 137 ».
- **Un de mes tests ne prouvait pas son titre** : « tous les seuils sont dans les bornes » énumérait des
  libellés codés en dur, donc il serait resté vert si quelqu'un ajoutait une puce « 3 j ». Il LIT maintenant les
  puces présentes et vérifie l'intervalle.
- **Audits** : `security-reviewer` — aucun critique ; 1 élevé (le CA, déjà corrigé de mon côté avant son rapport),
  2 moyens, 2 faibles. `reviewer` — 2 bloquants (dont un hors feature : `.claude/settings.json`), 5 importants,
  7 mineurs. Tout appliqué sauf la dette ci-dessous.

**Preuve (2026-09-26)** : backend `lint:check` **0** · `tsc` propre · **98 unit** · **481 e2e** (34 suites, un
seul passage) dont **23** de rapports produits ; app `flutter analyze` propre · **+395 ~46** dont **14** de
rapports. **Cinq contre-épreuves** : horloge sur tout mouvement, restriction aux transferts préparés,
cloisonnement du CA, filtre `VALIDEE` de l'horloge, permission de navigation — les cinq échouent quand on
retire la garde.

**Reste à faire / dette assumée**
- Pas de « charger plus » au-delà de 50 dormants ; l'écran annonce le total, il ne le déroule pas.
- Les trois classements ne filtrent pas `isActive` (la demande passée est un fait) ; les dormants oui.
  L'asymétrie est commentee dans le code.
- Le libellé de menu « Rapports » est large pour un écran qui ne couvre que les produits : à revoir quand le
  n°21 (Rapports ventes/stock/achats) arrivera, probablement dans le même écran.
- Le débit est bridé **par IP** et non par compte, comme partout dans le projet.
- Aucune épreuve sur appareil pour CET écran.

**Prochaine étape précise** : P1 **n°21 Rapports (ventes, stock, achats) + exports Excel/CSV & PDF**
(`docs/plan.md`, spec §21). Commencer par le SERVICE de lecture des trois rapports dans
`backend/src/reports/`, avant tout export : les utilitaires imposés par `CONVENTIONS.md` existent déjà
(`common/export/` pour Excel/CSV via `exceljs`, `common/pdf/pdf.ts` pour le PDF) — **ne pas en introduire
d'autres**. Attention au cloisonnement du CA, même règle que ci-dessus.

### 🚧 P1 #19 RÉAPPROVISIONNEMENT — SERVEUR + ÉCRAN LIVRÉS (2026-09-25 · **MEDMEDBEN**)
Spec §19. Ce qu'il faut racheter, et les alertes `STOCK_FAIBLE` / `RUPTURE` que le n°16 avait explicitement
reportées ici. **Aucune migration** : `minThreshold`, `safetyStock` et les deux valeurs d'enum existaient déjà
au schéma — vérifié avant d'appeler `db-migrator`.

- **La règle vit en UN seul endroit** : `backend/src/common/replenishment.ts` (`isLowStock`, `isOutOfStock`,
  `suggestedOrderQuantity`, `STOCK_BEARING_LOCATIONS`). Le tableau de bord avait déjà sa propre copie de
  « stock <= seuil » : elle a été remplacée par un appel. Trois consommateurs, une définition — sinon ils
  finissent par ne plus dire la même chose.
- **Quantité proposée = 2 × seuil + stock de sécurité − stock, plancher d'une unité.** Le double, pour que le
  produit ne redevienne pas « à racheter » à la vente suivante. ⚠️ **Le multiplicateur est un CHOIX, à
  confirmer par MEDMEDBEN** : la spec §19 illustre « stock 8, seuil 20 → 50 », soit un facteur plus large, et
  rien en base ne permet de le calculer (vitesse de vente et délai fournisseur sont remis à P2 n°22). Le
  changer ne touche qu'une fonction.
- **L'alerte ne part qu'au FRANCHISSEMENT**, et seulement sur une sortie. Contre-épreuve : garde retirée →
  **3 alertes identiques au lieu d'une**.
- **Le montant estimé a été RETIRÉ du DTO serveur** après l'avoir écrit : la quantité est modifiable à
  l'écran, un montant précalculé est faux dès la première frappe. Le client le calcule, une seule fois, là où
  la quantité vit.
- **L'écran ne commande RIEN** : la commande passe par `purchases/`. Sa préparation automatique est le n°22.

**Corrections des deux audits (second tour compris)**
- 🔴 **BLOQUANT, trouvé par les DEUX audits : un transfert déclenchait une fausse « RUPTURE URGENTE ».**
  Mon commentaire affirmait l'inverse. La première jambe d'une expédition est une **sortie du dépôt** (le
  transit ne reçoit que la seconde) : le total MAGASIN + DÉPÔT baissait donc vraiment, pour toute la durée du
  trajet. Un invariant écrit comme vrai et faux est le pire des défauts — un relais le croit. Corrigé en
  sortant sur `operationType === 'TRANSFER'` (un transfert déplace, il ne change pas ce qu'il faut racheter),
  avec le test e2e qui l'atteste.
- 🔴 **BLOQUANT, trouvé par la revue : une quantité saisie pouvait être attribuée à UN AUTRE PRODUIT.**
  Les tuiles n'avaient pas de `key` ; la liste se rafraîchit au battement de synchro et son ordre dépend de
  l'urgence, donc Flutter réassociait l'état des champs **par position**. Une commande fausse et invisible.
  `key: ValueKey(line.productId)` + `didUpdateWidget` pour reprendre une nouvelle proposition **sans jamais
  écraser une saisie**. Deux tests, et contre-épreuve : clé retirée → le « 50 » saisi reste sur l'autre ligne.
- **Mon propre test a rattrapé ma correction** : la déduplication « une alerte non lue suffit » étouffait la
  RUPTURE derrière un STOCK_FAIBLE non lu. Elle est désormais **par type** — une aggravation passe toujours.
- **Un catalogue importé remontait ENTIER en tête de liste** : tout produit actif sans ligne de stock compte
  zéro, donc « en rupture », en urgence maximale. Un produit qui n'a **jamais** eu de stock est désormais
  exclu — il n'est pas en rupture, il n'est pas encore entré au magasin. Deux tests.
- **Amplification de notifications** (audit sécurité) : une boucle sortie → correction → sortie réarmait le
  franchissement à chaque tour. Déduplication sur une alerte non lue du même type, dans la transaction.
- **Coût ajouté sur le chemin de TOUS les mouvements** (audit sécurité : une validation d'inventaire va jusqu'à
  1000 lignes dans UNE transaction, risque de dépasser le délai et de tout annuler). Court-circuit avant toute
  requête : le total est supérieur ou égal au stock de ce seul emplacement dès qu'aucun autre ne peut être
  négatif — donc si cet emplacement reste au-dessus du seuil et de zéro, aucun agrégat n'est fait. Le
  catalogue par défaut (seuil à 0) ne paie plus rien tant que le stock reste positif.
- Aussi : produit désactivé → aucune alerte (il n'est pas dans la liste) ; `STOCK_BEARING_LOCATIONS` utilisée
  **dans le SQL** au lieu d'une copie en dur ; `safetyStock` mort retiré du journal ; `sort` et `q` ne sont plus
  hérités puis ignorés (un paramètre annoncé dans l'OpenAPI et sans effet est un mensonge de contrat) ; libellé
  d'unité par la table du catalogue (« m » et non « metre ») ; champ `user` mort retiré de l'écran.
- **Deux de mes tests ne prouvaient rien**, corrigés : le test « décimales » calculait un résultat ENTIER (il
  passait même en tronquant) ; le test « une entrée n'alerte jamais » envoyait une perte négative, recevait un
  422 qu'il n'assertait pas, et passait **à VIDE**. L'entrée passe maintenant par le journal, et le refus de la
  perte négative est asserté. La suite e2e est aussi bornée au fournisseur du test : la base est partagée, et
  les résidus des autres suites repoussaient nos produits hors de la première page.
- **Audits** : `security-reviewer` — aucun critique ni élevé ; 3 moyens, 5 faibles. `reviewer` — 1 bloquant,
  4 importants, 9 mineurs. Tout appliqué sauf ce qui est en dette ci-dessous.

**Preuve (2026-09-25)** : backend `lint:check` **0** · `tsc` propre · **98 unit** · **458 e2e** (33 suites, un
seul passage) dont **24** de réapprovisionnement ; app `flutter analyze` propre · **+381 ~46** dont **13** de
réapprovisionnement. **Quatre contre-épreuves** : garde de franchissement, exclusion du TRANSIT, permission de
navigation, clé de tuile — les quatre échouent quand on retire la garde.

**Reste à faire / dette assumée**
- **À trancher par MEDMEDBEN** : le multiplicateur de la quantité proposée (ci-dessus) ; et le fait que la
  liste ignore `reservedQuantity` alors que l'anti-stock-négatif s'appuie dessus — un produit entièrement
  réservé est invendable mais n'est ni listé ni signalé. La réservation n'est pas encore utilisée (décision en
  attente plus haut dans ce fichier), donc aucun effet aujourd'hui.
- Pas de « charger plus » au-delà de 50 lignes, alors que cette liste est justement celle qui peut être longue
  au démarrage ; le compteur annonce le total sans l'indiquer.
- Le filtre `supplierId` existe côté API et n'est pas encore exposé à l'écran (il servira à préparer la
  commande d'un fournisseur, et la suite e2e s'appuie dessus pour être déterministe).
- Le débit est bridé **par IP** et non par compte, comme partout dans le projet : plusieurs postes du magasin
  partagent l'IP sortante, et l'écran se rafraîchit au battement de synchro. Si un 429 apparaît en usage réel,
  passer à un tracker par `user.id` pour les routes authentifiées (concerne tout le projet, pas cette feature).
- Aucune épreuve sur appareil, comme tout P1 : l'écran n'a jamais été ouvert par un humain.

**Prochaine étape précise** : P1 **n°20 Produits dormants / produits demandés** (`docs/plan.md`, spec §20).
Deux lectures à construire : les plus vendus / les plus demandés au dépôt / demandés mais indisponibles, et les
dormants (sans mouvement depuis une durée **configurable**, ex. 120 jours). Commencer par le service de lecture
dans un nouveau module `backend/src/reports/` (il porte déjà le tableau de bord) plutôt qu'un module à part :
ce sont des rapports, pas une entité. Aucune migration attendue — tout se déduit de `StockMovement`.

### 🔧 RÉPÉTITION COMPLÈTE DE LA RECETTE DE BUILD (2026-09-25 · **MEDMEDBEN**)

La recette `docs/BUILD.md` n'avait **jamais été exécutée** — elle était écrite, pas éprouvée. Rejouée entièrement
sur un **clone neuf du tag `v0.4.0-rc1`** (`git clone` réel, donc sans `.env`, sans `node_modules`, sans client
Prisma et **sans les fichiers Dart générés**) et sur une **base PostgreSQL vide** créée pour l'occasion, afin de
ne pas toucher la base de développement.

**Ce qui passe (étapes 2 à 6, sorties réelles)**
- `npm ci` : 897 paquets, **0 vulnérabilité**.
- `prisma migrate deploy` sur base vide : **toutes les migrations appliquées** (jusqu'à
  `20260924183258_problem_notification_enums`).
- `prisma generate` → client 7.10.0. `npm run seed` : 39 permissions, 3 rôles, emplacements, tarifs,
  TVA, et l'admin `admin@magasin.dz` avec `mustChangePassword = true`.
- `npm run build` → `dist/main.js`. `npm test` → **89 passés** (16 suites).
- Le serveur **compilé** (`start:prod`) démarre, `Connexion PostgreSQL établie`, `/docs` répond **200**.
- **Chaîne complète éprouvée par l'API**, ce que fera l'écran : connexion admin → 200 avec
  `mustChangePassword` → changement de mot de passe obligatoire → 200 → création d'un produit → **201 avec
  code-barres interne généré** (`2000000000015`) → relu dans la liste. C'est le contrôle du §8, fait côté
  serveur.
- `flutter pub get`, puis `dart run build_runner build` : **426 fichiers écrits en 181 s**.
- `flutter analyze` : **propre**. `flutter test` : **368 passés, 46 ignorés**.

**DEUX erreurs réelles à l'étape 7, dont une que la recette ne mentionnait pas**

1. **`Build step for pdfium failed: 1` → `Unable to generate build files`** (nouveau piège n°5).
   Le paquet `printing` **télécharge pdfium (2,6 Mo) depuis GitHub pendant la configuration CMake**, et
   **CMake ne réessaie pas**. L'archive reçue faisait **0 octet** ; le message ne parle pas du réseau. Cause
   établie à la main : `curl` sur la même URL rend `000` deux fois puis **`200` avec 2,6 Mo à la troisième** —
   l'URL est bonne, la liaison vers GitHub est intermittente. **Il suffit de relancer le build.**
   Écrit dans `BUILD.md` avec la commande de diagnostic. **C'est très probablement ce qui a bloqué l'agent de
   build**, et rien ne le lui disait.

2. **`fatal error C1083: 'atlstr.h'`** dans `flutter_secure_storage_windows` (piège n°1, déjà documenté — la
   recette avait raison). Vérifié : la **dernière** version du plugin (4.2.2) inclut toujours `atlstr.h`, donc
   **aucune mise à jour ne contourne ATL**. Ce poste n'a que Build Tools **2019 sans ATL**, d'où l'échec.
   ⚠️ **Et `flutter doctor` affiche `[√] Visual Studio` quand même** : il ne contrôle pas ATL. Le piège était
   donc indétectable avant la compilation. `BUILD.md` donne maintenant la commande qui cherche `atlstr.h`.

**Conclusion** : la chaîne backend + génération Dart + tests est **prouvée reproductible depuis zéro**. Il ne
reste qu'un **prérequis de machine** (le composant ATL) entre le tag et un `.exe`. Rien à corriger dans le
code : les deux corrections sont allées dans la recette.

**Reste à faire** : installer le composant ATL sur une machine (ici ou sur le poste de build) et finir
`flutter build windows --profile`. Tant que ce n'est pas fait, **aucun écran n'a été ouvert par un humain** et
la condition de merge sur `main` (en tête de ce fichier) n'est pas remplie.

### 🚧 P1 #18 SIGNALEMENT DE PROBLÈME — SERVEUR + ÉCRAN LIVRÉS (2026-09-25 · **MEDMEDBEN**)
Spec §26. Ce que l'équipe constate sur le terrain et que personne ne peut corriger seul. Migrations **additives**
`20260924181629_problems` et `20260924183258_problem_notification_enums` (1 table, 2 enums, 2 valeurs
d'enum de notification). Matrice figée dans `docs/permissions.md`.
- **Visible de TOUTE l'équipe — l'inverse des n°16 et n°17, et c'est voulu.** Un signalement est de
  l'information opérationnelle (stock faux, poste en panne), ni argent ni donnée personnelle : le cacher à
  celui qui va vendre l'article annule l'intérêt de l'avoir signalé. Ce qui est gardé, ce sont les
  **décisions** — attribuer et fermer restent à l'admin.
- **Ne corrige RIEN par lui-même** : un stock faux se répare par un inventaire ou un ajustement tracé.
  Un test e2e dédié vérifie qu'un signalement ne crée **aucun** mouvement de stock.
- **États gardés DANS la transaction** (correction de l'audit) : `transition()` relit la ligne, vérifie le
  statut de départ ET le droit d'y toucher sur la ligne relue. Deux clics simultanés ne peuvent plus faire
  passer un signalement deux fois. `EN_COURS` est facultatif ; seul `FERME` exige d'être passé par `RESOLU`.
- **Photo bornée AVANT lecture** (bloquant des deux audits) : `common/uploads.ts` (2 Mo, 1 fichier, 0 champ)
  câblé sur les signalements **et** sur les produits, qui avaient le même trou. Sans cette borne, un fichier
  de plusieurs centaines de Mo était chargé entièrement en mémoire avant le moindre contrôle.
  **Contre-épreuve faite** : borne retirée → le test « au-delà de 2 Mo » échoue.
- **`StorageService.get` ne peut plus tomber le processus** : un `ENOENT` émis sur un flux déjà rendu à
  l'appelant n'a pas d'écouteur. Le fichier est vérifié avant d'ouvrir le flux → 404 propre. Le cas arrive
  pour de bon : base restaurée sans le dossier de stockage.
- **Code mort éliminé en le câblant, pas en le supprimant** : `attachPhoto` et `assign` existaient côté app
  sans aucun bouton. La photo est dans la spec §26 et le serveur prévient l'admin **précisément** pour qu'il
  attribue — les deux sont donc dans la fiche. L'annuaire réutilise `GET /conversations/recipients` (n°17) :
  `/users` est réservé à l'admin, or l'écran doit nommer des membres.
- **Sélecteur de photo sorti du catalogue** vers `app/lib/core/photos.dart` (`pickPhotoProvider`,
  `compressPhoto`) : deux features l'utilisent, même limite serveur, même compression.
- **Vrai défaut trouvé par le nouveau test d'écran** : la photo en `width: double.infinity` dans un dialogue
  faisait échouer le calcul de mise en page (`input.isFinite`) — la fiche plantait à l'ouverture dès qu'un
  signalement portait une photo. Taille fixe 240×160.
- **Statut inconnu du serveur** : `ProblemStatus.unknown.wire` renvoyait `'FERME'` — filtrer dessus aurait
  rapporté les mauvais signalements. Il renvoie `null` (pas de filtre) ; même classe de bug que la régression
  d'enum du n°17.
- **Ménage MinIO fini** : les dernières références qui auraient envoyé un relais installer un service disparu
  sont parties (`CLAUDE.md`, `CONVENTIONS.md`, `schema.prisma`, `spec-fonctionnelle.md`, `DEPLOYMENT.md`,
  `infra/.env.example`). Les documents datés (revues, `plan.md`) gardent leur texte : c'est de l'histoire.
- **La photo était le SEUL chemin d'écriture non gardé dans la transaction** (bloquant, trouvé par les deux
  audits en second tour) : `attachPhoto` ne passe pas par `transition()`. Il lisait le statut, écrivait 2 Mo
  sur le disque, puis mettait à jour sans condition — une photo pouvait donc se poser sur un signalement
  fermé entre-temps (règle 7 cassée sur le dernier champ mutable). Remplaçé par un `updateMany` conditionnel :
  la base tranche. **Contre-épreuve isolante** : contrôle hors transaction retiré → le test passe encore
  (c'est bien la garde de transaction qui travaille) ; garde de transaction retirée aussi → il échoue.
- **`stream.pipe(res)` pouvait tuer le PROCESSUS** (moyen) : `pipe` ne transmet pas l'erreur de la source, et
  un `error` sans écouteur devient une `uncaughtException` qu'aucun filtre Nest n'attrape. Le `stat()` ferme le
  cas fréquent, pas la course (fichier disparu après ouverture, EIO, volume démonté). `stream.on('error', ...)`
  ajouté sur les **deux** routes de photo — celle des signalements et celle des produits, même motif.
- **Photos gardées en mémoire après déconnexion** (important) : `problemPhotoProvider` avait `keepAlive()`, ce
  qui annule l'`autoDispose` — interdit par `CONVENTIONS.md` sur un poste partagé. Retiré : recharger une
  image à la réouverture d'une fiche est un aller-retour, pas un problème.
- **Le correctif de `StorageService` n'était prouvé par RIEN** : les deux `404` de l'e2e passaient par la
  branche « pas de photo » et n'atteignaient jamais le `stat()`. `src/storage/storage.service.spec.ts` ajouté
  (5 tests) : fichier absent → 404 métier, et la garde de traversée de chemin de `pathOf` éprouvée pour de bon
  (`../`, chemin remontant par le milieu, vérification qu'aucun fichier n'est écrit dehors).
- **Contrat OpenAPI qui mentait** : les 5 transitions rendaient 201 Created tout en documentant 200 — aucune
  ne crée de ressource. `@HttpCode(HttpStatus.OK)` posé, e2e alignés.
- **Audits** : `security-reviewer` — aucun critique ni élevé ; 2 moyens (photo hors transaction,
  `pipe` sans écouteur), 3 faibles. `reviewer` — 2 bloquants (photo hors transaction ;
  `.claude/settings.json` dans le commit, voir ci-dessous), 3 importants, 7 mineurs. Tout appliqué sauf ce qui
  est listé en dette juste en dessous.
- ⚠️ **`.claude/settings.json` N'EST PAS dans ce commit et reste modifié en local.** Le diff élargit les
  permissions d'outils et ajoute un `additionalDirectories` sur la racine du projet ; il garde aussi des
  autorisations sur `.env.minio-root.example`, fichier supprimé le 2026-09-24. Un changement de configuration
  de permissions ne doit pas voyager dans un commit de feature : à trancher par **MEDMEDBEN** à part.
- **Preuve (2026-09-25, après le second tour d'audits)** : backend `lint:check` **0** · `tsc` propre ·
  **89 unit** · **434 e2e** (32 suites, **un seul passage**) dont **17** de signalements ;
  app `flutter analyze` propre · **+368 ~46** dont **14** de signalements (fiche, photo, attribution,
  formulaire). **Trois contre-épreuves** : borne de 2 Mo retirée → le test échoue ; garde « auteur ou
  admin » retirée → « un tiers ne peut pas joindre de photo » échoue ; garde de statut retirée de la
  transaction → « photo refusée sur un signalement déjà résolu » échoue (et passe encore quand seul le
  contrôle hors transaction manque — c'est bien la garde de transaction qui tient).
- **Reste à faire / dette assumée** :
  - aucune épreuve sur appareil (l'écran n'a jamais été ouvert par un humain, comme le reste de P1) ;
  - pas de « charger plus » au-delà de la première page (50) ;
  - le menu « produit concerné » du formulaire s'arrête à 200 produits **sans le dire** et sans recherche :
    au-delà, un produit devient insélectionnable. À traiter avec la recherche du catalogue ;
  - remplacement simultané de photo : deux envois en même temps laissent un fichier orphelin sur le disque
    (aucune perte, aucune fuite — du disque). Pas de balayage prévu ;
  - l'admin ne peut pas SE confier un signalement depuis l'écran : l'annuaire réutilisé
    (`GET /conversations/recipients`) exclut l'appelant, alors que le serveur l'accepterait. Sens inoffensif
    (l'UI refuse ce que le serveur permet), et « Je m'en occupe » fait déjà le geste.

**Prochaine étape précise** : P1 **n°19 Réapprovisionnement** (`docs/plan.md`). Elle emporte le reste de la
liste §18 tranchée plus haut : les alertes `STOCK_FAIBLE` / `RUPTURE` partent avec elle, pas avec le n°16.
Commencer par le seuil de réapprovisionnement sur `Product` (migration additive, subagent `db-migrator`).

### 🚧 P1 #17 COMMUNICATION INTERNE — SERVEUR + ÉCRAN LIVRÉS (2026-09-24 · **MEDMEDBEN**)
Spec §25. Fils de discussion magasin ↔ dépôt et admin ↔ membres. Migration **additive** créée par le subagent
`db-migrator` : `20260923231224_conversations_messages` (3 tables, 2 valeurs d'enum, aucune perte possible).
- **Garde sur la PARTICIPATION, pas sur un rôle** : un fil dont je ne fais pas partie répond **404** (un 403
  confirmerait son existence, donc son sujet). L'admin n'a AUCUN accès de modération et il n'existe pas de
  route pour s'ajouter à un fil — décision écrite dans `docs/permissions.md`, à trancher avant tout code si un
  besoin de modération apparaît.
- **Annuaire dédié** `GET /conversations/recipients` (id + nom) : `/users` est réservé à l'admin, et l'audit a
  montré que sans cette route **deux rôles sur trois ne pouvaient pas ouvrir un fil** — le formulaire tombait
  en erreur. C'est le magasinier qui a le plus besoin de poser une question.
- **Volontairement pauvre** : pas de pièce jointe, pas de quantité, pas de produit, pas de statut, pas de
  recherche. C'est CETTE pauvreté qui tient la règle de la spec §25 (« une opération métier ne doit jamais
  être remplacée par un message »), pas le bandeau d'avertissement. **À refuser explicitement** le jour où on
  demandera « juste » une pièce jointe ou un champ quantité : la règle tomberait avec.
- Ouvrir un fil vaut **lecture** (les non-lus tombent, et ses alertes sont soldées — une alerte est faite pour
  être traitée). Message et alertes dans la MÊME transaction. Fil clos = lecture seule, rien n'est supprimé.
- **Régression évitée de justesse** : ajouter `MESSAGE`/`CONVERSATION` aux enums serveur cassait le décodage
  de TOUTE la boîte de notifications côté app (badge compris) — la feature n°16, livrée la veille. Corrigé, et
  la classe de bug fermée : les enums de notification ont désormais une valeur de repli `unknown`, donc un
  serveur plus récent ne peut plus casser l'écran. Test dédié ajouté.
- **Audits** : `security-reviewer` — aucun critique ; 1 élevé (annuaire, ci-dessus), 1 moyen (débit bridé :
  20 fils/min, 60 messages/min — un message écrit une alerte par participant), 3 faibles corrigés.
  `reviewer` — 2 bloquants (décodage d'enum ; formulaire inutilisable) et 6 importants, traités.
- **Preuve (2026-09-24)** : backend `tsc` propre · lint 0 · **84 unit** · **417 e2e** (dont **10** de conversations) ; app `flutter analyze`
  propre · **+354 ~46** (7 tests d'écran + 2 de décodage d'enum). Contre-épreuve : filtre de participation retiré
  → le test « un fil dont je ne fais pas partie n'existe pas » échoue.
- **Reste à faire** : « charger plus » au-delà de 200 messages dans un fil (borne posée) ; l'app recharge le
  fil entier après une réponse alors que le serveur la renvoie déjà.

### 🚧 P1 #16 NOTIFICATIONS — SERVEUR + ÉCRAN LIVRÉS (2026-09-23 · **MEDMEDBEN**)
Spec §18. Boîte de réception par compte ; l'alerte est écrite **dans la transaction de l'opération** qui la
déclenche (règle 3) : pas d'opération sans alerte, pas d'alerte orpheline. Personne n'est prévenu de sa propre
action.
- **Cloisonnement du DESTINATAIRE, pas de permission** : `userId` vient toujours du token ; l'admin n'a aucun
  chemin vers la boîte d'un collègue. Une notification qui n'est pas la mienne n'est pas « interdite », elle
  n'existe pas pour moi (`updateMany` borné, donc aucun oracle d'existence). Ligne ajoutée dans
  `docs/permissions.md`, avec la règle : **jamais dans un message ce que le destinataire ne peut pas lire à
  l'écran** (le montant a été retiré de l'alerte de réception — elle survit à un changement de rôle).
- **Émissions livrées** : demande au dépôt, demande prête, transfert en route, transfert reçu, demande
  refusée, demande **annulée** (le dépôt préparait peut-être), réception et réception **partielle** (distinguées),
  commande fournisseur **confirmée** (le magasinier l'apprenait par aucun canal), **écart d'inventaire** à valider
  (à la clôture du comptage, pas à chaque ligne).
- **Reste de la liste §18, tranché** : `STOCK_FAIBLE` / `RUPTURE` partent avec le **n°19 Réapprovisionnement**
  (le tableau de bord les affiche déjà, et l'endroit unique est le journal de stock) ; les alertes pilotées par
  une DATE (retard fournisseur, échéance client, dette, inventaire à faire, tâches du jour/en retard) exigent un
  ordonnanceur — le dossier `automation/` est vide — et partiront en bloc avec le n°19 et le planning n°10.
- **Écran** : boîte de réception, non lues distinguées, « Tout marquer lu » ; toucher une alerte la marque lue
  ET ouvre l'opération quand ce compte a l'écran (sinon elle informe, sans bouton mort). Badge de non lues dans
  la barre latérale et sur l'onglet mobile — **y compris sur « Plus »**, où « Notifications » tombe sur un
  téléphone, sinon l'alerte serait invisible. Le badge suit le **battement du coordinateur de synchro** : sans
  cette dépendance, il était calculé une fois par session et une demande posée après ne s'affichait jamais
  (bloquant relevé par `reviewer`). Rien n'est gardé sur l'appareil : une alerte périmée envoie travailler pour
  rien. Déconnecté : zéro, et aucun appel.
- **Rétention** : les alertes LUES de plus de 90 jours sont effacées au moment où l'utilisateur fait « tout
  marquer lu » — purge opportuniste, pas d'ordonnanceur à surveiller.
- **Audits** : `security-reviewer` — aucun critique/élevé ; 2 moyens (lecture non fraîche, aucune purge) et
  4 faibles corrigés (compte désactivé notifié, montant dans le corps, badge du compte précédent, code mort).
  `reviewer` — 2 bloquants (badge jamais rafraîchi ; `notifyTransition` sans aucune preuve) et 5 importants,
  tous traités sauf ce qui est tranché ci-dessus.
- **Preuve (2026-09-23)** : backend `tsc` propre · lint 0 · **84 unit** · **407 e2e** (dont **11** de
  notifications : cycle complet du transfert, annulation, compte désactivé, boîte d'un collègue) ; app
  `flutter analyze` propre · **+345 ~46** (6 tests d'écran, badge des deux coquilles). Contre-épreuves :
  cloisonnement du destinataire retiré → test en échec ; exclusion de l'auteur retirée → test en échec.
  **Note d'honnêteté** : la première version de ce second test ne prouvait RIEN (l'auteur n'était pas
  destinataire) ; il a été refait avec un admin, qui l'est.
- **Reste à faire pour clore le n°16** : `docs/plan.md` annonce « temps réel via **WebSocket** » — on est
  aujourd'hui sur le battement de synchro (30 s), ce qui suffit au magasin mais n'est pas ce qui est écrit ;
  à trancher avec MEDMEDBEN. Pas de « charger plus » sur la boîte (le serveur pagine déjà).

### 🚧 P1 #15 TABLEAU DE BORD — SERVEUR + ÉCRAN LIVRÉS (2026-09-23 · **MEDMEDBEN**)
Spec §21 : « un résumé, **ne pas surcharger** ». Un SEUL point d'entrée, `GET /api/dashboard`, ouvert aux trois
rôles : ce sont les PERMISSIONS du compte qui décident du contenu, bloc par bloc.
- Un bloc interdit vaut **`null`**, jamais 0 — un 0 se lirait « aucune alerte ». Blocs : `sales` (`sale.create`),
  `stock` (`stock.read.*`), `transfers` (`transfer.*`), `purchases` (`reception.create`), `customers`
  (`customer.read`), `suppliers` (`supplier.read`), `tasks` (`planning.task.read`).
- **CA du jour cloisonné** : le vendeur voit le sien, l'admin voit tout (même règle que la liste des ventes).
  Ventes VALIDÉES seulement. Montants en centimes, formatage à l'affichage.
- **Alertes de stock** : sous le seuil (`minThreshold > 0`) et ruptures, calculées sur le stock MAGASIN + DÉPÔT —
  le TRANSIT est exclu, une marchandise en route n'est pas disponible. 5 lignes au plus, les plus urgentes.
- **Dettes** : mêmes formules que les fiches client/fournisseur (dette fournisseur = reprise + reçu − payé).
- **Mes tâches** : chacun ne voit QUE les siennes, l'admin compris (le planning complet est son écran).
- **Vrai décalage de fuseau corrigé au passage** : `parseApiDate(localDate(now))` rend minuit **UTC**, soit 01 h à
  Alger — une vente encaissée entre minuit et 01 h était comptée sur la veille. Nouveau
  `startOfLocalDay()` (`common/document-number.ts`) pour toute borne comparée à un HORODATAGE réel ; minuit UTC
  reste la bonne borne pour une date PURE (`dueDate`), enregistrée ainsi.
- **Lecture SENSIBLE** (`@RequireFreshAccess`, audit sécurité) : les droits sont relus en BASE, pas pris dans le
  token — sans cela un admin rétrogradé gardait la vue globale (CA de tout le magasin, dettes) pendant 15 min.
  Débit bridé à 30/min (un résumé coûte une quinzaine de requêtes dont un parcours du catalogue).
- **Écran d'accueil Flutter** (`app/lib/features/home/`) : le placeholder est remplacé. Une carte par bloc rendu
  par le serveur — un bloc absent n'affiche RIEN. Desktop : grille de cartes fixes. Mobile : deux par ligne
  (une seule faisait défiler le résumé sur trois écrans). Les cartes sont cliquables vers leur écran, et seuls
  « Nouvelle vente » et « Scanner » (mobile) sont proposés en raccourcis : le reste du menu est déjà à une tape.
  Hors ligne, le résumé manque (il n'est PAS gardé sur l'appareil : un CA périmé est un CA faux) mais les
  raccourcis restent utilisables — c'est là qu'ils servent le plus.
- **Navigation entre coquilles** : `requestedDestinationProvider` (`ui/navigation.dart`) ne transporte qu'un
  LIBELLÉ, que chaque coquille résout contre `destinationsFor(user)` — un libellé inconnu est jeté, aucun écran
  interdit ne s'ouvre. La demande est consommée après la frame, sinon l'onglet se rouvrirait sans fin.
- **Preuve (2026-09-23, après corrections d'audit)** : backend `tsc` propre · lint 0 · **84 unit** · **396 e2e**
  (dont **12** de tableau de bord) ; app `flutter analyze` propre · **+338 ~46** (8 tests d'accueil, 14 de
  coquille) · captures `45_accueil_desktop` et `46_accueil_mobile` régénérées et relues. Contre-épreuves faites :
  cloisonnement du CA retiré → test en échec ; filtre de permission forcé à vrai → 2 tests en échec ; suivi de
  destination retiré de la coquille → test en échec.
- **Audits — corrigés avant commit.** `security-reviewer` : 2 moyens (droits relus en base, débit bridé) et
  1 faible (bloc stock exigeant les DEUX droits de lecture) → corrigés, avec le test e2e du rôle retiré.
  `reviewer` : **bloquant B1** — le retard client retranchait TOUS les règlements, donc un client réglant une
  facture pas encore due faisait disparaître sa créance échue et l'alerte sautait en silence ; corrigé en
  reprenant la formule de `SalesService.customerOverdue` (seuls les règlements rattachés à une vente échue).
  **B2** — les deux blocs d'argent n'étaient éprouvés que par leur présence : 2 e2e ajoutés (c'est eux qui
  auraient attrapé B1). **I1** — la dette fournisseurs est maintenant soldée PAR fournisseur puis les soldes
  positifs additionnés : un fournisseur payé d'avance n'efface plus la dette des autres, et le total réconcilie
  avec l'écran Fournisseurs. **I2** — une carte n'est cliquable que si l'écran visé est ouvert à ce compte (les
  droits d'un bloc et ceux de son écran ne coïncident pas toujours au cumul de rôles). **I4** — cas desktop du
  suivi de destination ajouté. Mineurs : état « Rien à résumer », plus de `toString()` d'exception à l'écran,
  marge partagée au lieu d'être réécrite en dur, doublure de test unique, « Réessayer » éprouvé.
- **Écarts assumés, à trancher par MEDMEDBEN** : (1) le **magasinier voit le total des dettes clients** —
  conforme à la lettre de `docs/permissions.md` (il a `customer.read`), mais cette ligne visait des fiches, pas
  un agrégat financier du magasin ; (2) l'accueil MOBILE affiche les 7 blocs, là où la spec §21 dit « uniquement
  urgent / important aujourd'hui » — garder « Dettes fournisseurs » sur téléphone ? ; (3) `stockAlerts()`
  parcourt le catalogue actif en mémoire (commentaire `ponytail` sur place : passer en `groupBy` SQL si le
  catalogue grossit).
- **Balayage du bug de fuseau à terminer** (relevé par `reviewer`) : `startOfLocalDay` corrige la borne du CA,
  mais `cash-sessions.service.ts` compare encore `openedAt` (horodatage réel) à `parseApiDate(from/to)` = minuit
  UTC — même décalage d'une heure sur les filtres de caisse. À reprendre avec la prochaine feature qui touche à
  la caisse ; `AuditService.startOfLocalDay` (privé, quasi-homonyme) sera réutilisé ou renommé à cette occasion.
- **Reste à faire pour clore le n°15** : graphiques (repoussés au module Rapports, P1 n°21) et relecture humaine
  des deux captures.

### 🚧 P1 #14 RÉCEPTION / PRÉPARATION / INVENTAIRE MOBILES — LISTES HORS-LIGNE (2026-09-23 · **MEDMEDBEN**)
Le manque réel (tracé en P0 #12 tranches D et E) : les écrans se chargeaient EN LIGNE, donc au dépôt sans
réseau ils ne s'ouvraient pas — inutile que la saisie, elle, sache attendre.
- **Cache local par COMPTE** (`CachedDocuments`, schéma Drift **v5** ; `DocumentCache`) : **transferts et
  inventaires**. Les COMMANDES FOURNISSEURS en sont exclues (prix d'achat + fournisseur interdits en local,
  audit sécurité) : une réception se saisit toujours hors-ligne, mais l'écran doit avoir été ouvert avant.
- `onlineOrCached` + `CachedList` : la PROVENANCE voyage avec la liste (`cachedAt`), le bandeau la date et le
  retour du réseau relit la liste — un bandeau branché sur l'état du réseau laissait afficher du périmé comme
  frais (audit sécurité, élevé). Sans copie ou copie de plus de 72 h → l'écran reste « hors ligne » (la copie
  périmée est effacée) ; une liste VIDE descendue, elle, s'ouvre (revue, bloquant) ; un refus métier remonte
  tel quel. Ordre du serveur conservé (`rank`). Purge à la DÉCONNEXION.
- **Comptage d'inventaire toujours EN LIGNE** : le bandeau le dit sur cet écran, et le formulaire aussi.
- **Écarts assumés, écrits dans `docs/context.md` §10** : lecture réseau d'abord (pas « cache-first ») ;
  l'état « en attente de synchronisation » n'est pas encore porté ligne par ligne dans ces listes.
- **Audits** : `security-reviewer` (2 élevés : bandeau branché sur le réseau, commandes fournisseurs en local ;
  3 moyens : purge, borne d'âge, droits révoqués ; 2 faibles) et `reviewer` (bloquant : liste vide non
  mémorisée ; importants : ordre, cache-first, preuves manquantes, purge) → tout corrigé ou tracé.
- **Preuve (2026-09-23)** : app `flutter analyze` propre · **+328 ~44** (10 tests de cache/repli, test d'écran
  « hors ligne : liste du 22/09/2026 », migration v4→v5 avec la file qui survit) · **44 captures**.
- **Reste à faire pour clore le n°14** : ergonomie mobile fine des trois écrans, marquage « en attente » par
  ligne, et preuve sur appareil — même blocage NDK que le n°13.

### 🚧 P1 #13 SCANNER CODE-BARRES (MOBILE) — CODE ÉCRIT, **PREUVE APPAREIL MANQUANTE** (2026-09-22 · **MEDMEDBEN**)
Spec §27. **Pas « terminé » au sens de CLAUDE.md** : la seule partie non prouvée est justement celle qui peut
casser — la caméra. `flutter build apk` et un scan réel restent à faire, et le NDK Android de ce poste est
cassé (voir l'incident du 2026-09-20). **À faire par MEDMEDBEN avec un téléphone** : build APK, scan d'un
produit connu, d'un code inconnu, et refus de la permission caméra.
- Entrée **« Scanner » mobile uniquement** (`AppDestination.mobileOnly`, filtrée par la coquille desktop) : au
  poste, la douchette USB agit déjà dans Vente. Elle tombe dans « Plus » (2 tapes) ; un accès direct viendra
  avec le tableau de bord mobile (P1 n°15).
- **Dépendance** : `mobile_scanner` ^7.4.2 (seule bibliothèque de scan, CONVENTIONS.md), décodage sur
  l'appareil ; permission `CAMERA` déclarée, caméra NON exigée à l'installation.
- `ScanScreen` : un seul code à la fois (`firstBarcode`, testée) ; caméra arrêtée pendant l'affichage du
  résultat ET quand l'app passe en arrière-plan ; états explicites à la place de l'écran noir anglais du
  paquet (permission refusée → message + « Réessayer »).
- `ScannedProductSheet` (testable sans caméra) : produit du catalogue LOCAL (le scan répond hors ligne), prix
  du **tarif du client choisi au panier** (sinon tarif par défaut), stock du SEUL produit scanné
  (`productStockProvider`), « Ajouter au panier » selon les droits ; prix et stock masqués sans `price.read`
  / `stock.read.store`. Un refus de droit ne se déguise pas en « hors ligne ». Code scanné borné et nettoyé
  avant affichage. `productForBarcode` est partagée avec la douchette de l'écran Vente.
- **Audits** : `security-reviewer` — aucun critique/élevé (coût d'achat jamais affiché, action alignée sur le
  guard, paquet sans réseau ni télémétrie) ; 4 faibles corrigés. `reviewer` — PAS OK : B1 preuve appareil
  (ci-dessus, reste à faire), B2 état d'erreur caméra, I3 cycle de vie, I4 stock du produit seul, I5 tarif du
  client → tous corrigés sauf B1.
- Preuves partielles : app `flutter analyze` propre · **10 tests de scan** · **44 captures** (`44_scan_mobile`
  vérifiée). Il MANQUE la preuve appareil.

### 🚧 P0 #12 RACCORDEMENT HORS-LIGNE — EN COURS (2026-09-21 · **MEDMEDBEN**)

**État de départ constaté** : le moteur de sync existe (serveur `POST /api/sync` + file Drift + `SyncEngine`),
mais **rien dans l'app ne met en file ni ne déclenche la synchronisation** — toute écriture passe en ligne.
Un seul handler serveur (`MANUAL`, perte/casse), et même lui n'est appelé par aucun écran.

**Principe retenu (chemin hybride)** : chaque écriture tente d'abord EN LIGNE ; si le réseau manque
(`ApiException.isOffline`), elle part dans la file **avec la MÊME clé que l'intention en ligne**. Raison : si la
requête en ligne est arrivée au serveur mais que la réponse s'est perdue, la mutation mise en file sera
RECONNUE (même `clientMutationId` que l'entité) au lieu d'être appliquée une seconde fois. Chaque handler de
sync appelle donc le MÊME cœur que la route en ligne, y compris son contrôle « déjà enregistrée ».

**Tranches (chacune testée, contre-éprouvée et poussée avant la suivante)** :
- [x] **A — Socle app** (livrée, auditée) — voir le détail juste après la liste.
- [x] **B — Vente hors-ligne** (livrée, auditée) — détail après la liste.
- [x] **C — Caisse hors-ligne** (livrée, auditée) — détail après la liste.
- [x] **D — Réception hors-ligne** (livrée, auditée) — détail après la liste.
- [x] **E — Transferts et règlements clients** hors-ligne (livrée, auditée) ; comptage d'inventaire : reste en ligne (voir détail).
- Restent EN LIGNE, volontairement : facturation (numéro légal), validation d'inventaire et de pertes (geste
  admin), commandes et paiements fournisseurs, fiches produits/clients/fournisseurs, planning, comptes —
  gestes de bureau, faits au poste fixe, où un « dernier écrivain gagne » masquerait des conflits.

**Tranche A — livrée (2026-09-21)**
- **Serveur (N6b)** : le lot `POST /api/sync` porte `authorUserId` (obligatoire, 400 sinon). Différent du porteur
  du token → tout le lot `NON_TRAITEE` / `SYNC_AUTHOR_MISMATCH`, rien traité ni mémorisé, trace `warn` sans
  contenu. Décision écrite dans `docs/context.md` (2026-09-21).
- **App** : `SyncCoordinator` (`data/sync/sync_coordinator.dart`, écouté par `AdaptiveShell`) pousse la file à la
  connexion, au retour du réseau et toutes les 30 s ; le cycle d'un compte ne s'affiche jamais au suivant.
  `SyncEngine` : un cycle en cours PAR AUTEUR. `writeOnlineOrQueue` (`core/offline_write.dart`) : essai en ligne,
  sinon mise en file sous la MÊME clé et le MÊME corps ; l'auteur est lu AVANT l'attente réseau et rien n'est mis
  en file si le compte a changé entre-temps. L'indicateur d'en-tête ouvre le **panneau de synchronisation**
  (`ui/widgets/sync_panel.dart`) : attente, « Synchroniser maintenant », rejets avec motif et « Abandonner »
  confirmé — `discard` ne supprime qu'une mutation REJETÉE du compte connecté.
- **Audits** : `reviewer` OK (3 importants corrigés : contrat de sync documenté, précondition écrite, `kick`
  sans exception ni fuite d'état entre comptes) ; `security-reviewer` : 1 élevé corrigé (**E1** : l'auteur était
  lu après l'`await`, une opération de A pouvait partir étiquetée B — contre-éprouvé), faibles F1-F3 corrigés
  (log réduit au type d'erreur en debug, `discard` borné, e2e auteur absent/mal formé).
- **Exigences reportées sur B-E** : **M1** chaque handler reconnaît l'entité déjà créée en ligne sous la clé
  (sinon doublon ou faux rejet) ; **M2** une intention nomme UNE opération (`sale:<idPanier>`), jamais un geste
  générique. `writeOnlineOrQueue` n'a pas encore d'appelant : la tranche B la branche.
- **Preuve (2026-09-21)** : backend `lint:check` 0 · **82** unit · **317** e2e (23 suites, un seul passage) ;
  app `flutter analyze` propre · **+291 ~43**. Contre-épreuves : déclenchement au retour du réseau retiré → test
  en échec ; garde E1 retirée → test en échec.

**Tranche B — vente hors-ligne, livrée (2026-09-22)**
- **Serveur** : handler de sync `SALE` (`sync/handlers/sale.handler.ts`) = le MÊME cœur que `POST /sales`
  (`SalesService.createInTx`, extrait avec `replay`). TICKET seulement ; `expectedTotalTtc` obligatoire ; prix du
  tarif COURANT (écart → `SALE_TOTAL_CHANGED`) ; une vente déjà créée en ligne sous la clé est RECONNUE (M1) ;
  datée de l'appareil si plausible (0 à 72 h), sinon du sync ; échéance jugée au jour de la VENTE. (Prix :
  voir « Prix modifiable en vente » plus bas — le prix de l'appareil fait foi depuis le 2026-09-22.)
- **Caisse (audit sécu, élevé)** : la vente porte la caisse où les espèces sont entrées (`cashSessionId`,
  obligatoire hors-ligne) ; si ce n'est plus la caisse ouverte au sync → `CASH_SESSION_CLOSED`. Premier essai
  (comparer l'heure de la vente à l'ouverture de caisse) rejeté au contre-audit : contournable par une heure
  « non plausible », et faux refus sur un poste en retard. Côté app, **clôture refusée tant que la file du
  compte n'est pas vide** ; encaissement en espèces bloqué sans caisse connue ouverte.
- **Rejets tracés** : tout rejet de sync (sauf refus d'accès, déjà journalisé et qui pourrait noyer
  l'Historique) écrit un `AuditLog` `REJECT` (`SyncMutation`) — migration additive
  `20260921230000_audit_reject` ; visible dans l'Historique de l'admin (« Opération hors ligne » / « Refus à la
  synchronisation »). Raison : une vente refusée a pu avoir lieu physiquement.
- **Course en ligne ↔ sync** (même vente, réponse en ligne perdue) : le moteur répond « réessayer » quand
  `handler.existsForKey` trouve l'entité, au lieu d'un faux rejet définitif ; e2e concurrent qui échoue 5/5
  sans ce correctif.
- **App** : l'encaissement passe par `writeOnlineOrQueue` (même corps en ligne et en file, `id` = panier) ; hors
  réseau, reçu « Vente en attente de synchronisation » (jamais un ticket) ; garde « trop longtemps hors ligne ».
- **Audits** : `reviewer` PAS OK → B1 (test e2e cassé : `SALE` n'était plus « sans handler »), I1 échéance, I2
  course : corrigés ; `security-reviewer` : élevé caisse + moyens (rejets tracés, échéance) + faible (détection
  d'unicité) corrigés, tests ajoutés (remise, champs forgés, clé d'un autre compte, horloge).
- **Risques connus, à décider par MEDMEDBEN** : (1) une vente hors-ligne REFUSÉE (prix changé, stock, caisse)
  n'a que « Abandonner » côté vendeur — l'admin la voit dans l'Historique, mais aucun écran de régularisation ;
  (2) une vente À CRÉDIT hors-ligne peut être antidatée jusqu'à 72 h par un appel direct à /sync (pas de caisse
  pour la borner) ; (3) la vente reconnue en ligne puis par la file laisse une entrée d'audit « Création »
  (le contrat §4.4 audite toute mutation synchronisée ; les ventes en ligne, elles, ne le sont pas).
- **Preuve tranche B (2026-09-22)** : backend `lint:check` 0 · **82** unit · **337** e2e (24 suites, un seul
  passage) ; app `flutter analyze` propre · **+295 ~43**. Contre-épreuves (garde retirée → test en échec) :
  reconnaissance de la vente en ligne (2 tests), caisse de la vente, échéance au jour de la vente, course
  en ligne ↔ sync (5/5 en échec), garde « trop longtemps hors ligne ».

**Tranche C — caisse hors-ligne, livrée (2026-09-22)**
- **Serveur** : handler `CASH_SESSION` (`OPEN`/`CLOSE`) sur le MÊME cœur que les routes (`openInTx`/`closeInTx`
  /`replayOpen` extraits ; `actor` null → seule la sync audite, pas de doublon ; `alreadyRecordedOnline` quand
  la file ne fait que reconnaître un geste fait en ligne). Id de caisse généré par l'appareil ; ouverture et
  clôture datées de l'appareil (borne plausible commune, `plausibleDeviceTime`). `existsForKey` limité à l'auteur.
- **App** : état de caisse = dernière ouverture/clôture EN FILE, sinon dernier état serveur conservé sur
  l'appareil (`LocalSettingsStore`, par compte). Hors ligne sans état connu : « Caisse indisponible », aucune
  ouverture proposée. Clôture : synchro tentée d'abord, puis PAR LA FILE si des ventes attendent encore
  (remplace le refus de la tranche B) ; vente dont la caisse est encore en file → par la file aussi. Badge
  « Caisse ouverte · en attente de synchronisation ».
- **Bug latent corrigé** : « Ouvrir la caisse » lisait un provider auto-libéré jamais surveillé → « Magasin
  introuvable » (même en ligne).
- **Audits** : `reviewer` PAS OK (B1 « Ouvrir hors ligne » après redémarrage → cascade de rejets ; B2 état
  local bloqué après rejet ; I1 dates de caisse ; I2 vente avant l'ouverture en file ; docs) et
  `security-reviewer` (élevé = B1 ; audit trompeur ; dates ; `existsForKey`) : tout corrigé — l'état local
  dérive désormais de la file, un rejet ou une confirmation le recale sans intervention.
- Non fait, assumé : note d'une clôture rejouée non comparée (aucun impact argent).
- **Preuve tranche C (2026-09-22)** : backend `lint:check` 0 · **82** unit · **344** e2e (25 suites, un seul
  passage) ; app `flutter analyze` propre · **+298 ~43** ; **43 captures** régénérées (écran Vente vérifié).
  Contre-épreuves : reconnaissance d'une ouverture faite en ligne ; mémoire du dernier état de caisse (2 tests).
- **Prochaine étape précise** : tranche D — réception hors-ligne (spec §15). Handler `RECEPTION` sur le cœur de
  `ReceptionsService` (à extraire en `createInTx`/`replay`, comme la vente), `existsForKey` (clé de réception, par
  auteur), reconnaissance en ligne ; côté app, formulaire de réception via `writeOnlineOrQueue` (intention
  `reception:<idFormulaire>`), reçu « en attente ». Attention : prix d'achat pris de la COMMANDE (audit P0 #7).

**Tranche E — règlements clients et transferts hors-ligne (2026-09-22)**
- **Règlement client** : handler `CUSTOMER_PAYMENT` sur le cœur de `CustomersService` (`payInTx`/`replayPayment`
  extraits) ; caisse du règlement obligatoire hors-ligne (`CASH_SESSION_CLOSED` sinon) ; relu sous le verrou
  client — preuve DÉTERMINISTE (appel direct du cœur sous verrou sur un règlement existant ; la course réelle ne
  s'est pas produite en test : le paiement en ligne est trop rapide). App : `payCustomer` via `writeOnlineOrQueue`,
  refusé sans caisse connue ouverte ; `_retryable` supprimé (la file le remplace).
- **Transferts** : handler `TRANSFER` à étapes (`action`), droits par étape, étape déjà faite reconnue par l'état
  atteint sous `lockTransfer` ; `TransfersService` : `requestInTx`, transitions exécutables dans la transaction
  du moteur (`db`), audit laissé au moteur. App : toutes les étapes via `writeOnlineOrQueue`, une étape passe
  derrière celles déjà en file (`queueOnly`), message « pas encore fait ».
- **Comptage d'inventaire : RESTE EN LIGNE.** Écrit puis RETIRÉ après l'audit sécurité : le serveur ne sait pas dater
  un comptage hors-ligne (heure appareil falsifiable pour masquer un vol ; mouvements hors-ligne du même appareil
  datés de leur synchro → écart fantôme retiré deux fois à la validation). Voir docs/context.md §9. À reprendre
  avec l'inventaire mobile (P1 n°14) : horodatage d'opération par mouvement + contrôle admin — **décision à
  prendre par MEDMEDBEN**.
- **Audits** : `security-reviewer` (2 élevés sur le comptage → retiré ; 2 moyens : clôture de transfert reconnue
  sans la règle auteur/dépôt, étape « déjà faite » par un AUTRE confirmée et attribuée → corrigés : règle vérifiée
  avant, reconnaissance réservée au même membre, sinon refus tracé ; faibles : `paidAt` jamais avant l'ouverture
  de la caisse, refus d'accès des handlers journalisés sans audit comme ceux du moteur, tests ajoutés).
- **Limite commune** (comme la réception) : listes (transferts) chargées EN LIGNE — le hors-ligne
  couvre la coupure pendant le geste. Cache local = P1 n°14.
- **Revue `reviewer`** (PAS OK, 2 bloquants reproduits) → corrigés : une correction de préparation hors-ligne était
  « reconnue » et jetée (préparation réappliquée tant que préparable ; contre-épreuve) ; le routage des refus
  FORBIDDEN vers « non audité » faisait perdre la trace de refus MÉTIER (vente à crédit, réception hors
  commande) → tout refus pendant l'application est de nouveau audité (e2e). Importants : clôture jamais reconnue,
  audit des étapes aussi détaillé qu'en ligne (lignes et quantités), test concurrent de la demande. Mineurs
  laissés, tracés : double relecture du règlement (marqueur d'audit `offline` dans le cas rare d'une course
  gagnée sous verrou) ; `_behindQueue` volontairement large.
- **Preuve tranche E (2026-09-22)** : backend `lint:check` 0 · **82** unit · **384** e2e (28 suites, un seul
  passage) ; app analyze propre · **+305 ~43**. Contre-épreuves : relecture sous verrou du règlement (test
  déterministe), étape reconnue seulement par le même membre, règle de clôture avant reconnaissance, correction
  de préparation réappliquée, droits par étape.
- **Prochaine étape précise** : P0 terminé côté code. Avant P1 : (1) décisions en attente de MEDMEDBEN (listées
  dans ce fichier : vente refusée sans écran de régularisation, antidatage 72 h des ventes à crédit, plancher
  « plus bas tarif » provisoire, comptage d'inventaire hors-ligne) ; (2) relecture humaine des captures ; (3)
  merge `develop` → `main` après validation ; puis P1 n°13 (scanner code-barres mobile) selon `docs/plan.md`.

**Tranche D — réception hors-ligne (2026-09-22)**
- **Serveur** : handler `RECEPTION` sur le MÊME cœur que `POST /receptions` (`createInTx`/`replay` extraits ;
  `actor` null → seule la sync audite) : surlivraison refusée, prix d'achat de la COMMANDE (celui du bon ignoré),
  hors commande = ADMIN, stock par le journal, coût et dette mis à jour. Réception déjà faite en ligne sous la
  clé → reconnue (`alreadyRecordedOnline`) ; `existsForKey` par auteur ; datée de l'appareil (borne plausible).
- **App** : `ReceptionsActions.receive` via `writeOnlineOrQueue` (id = clé d'intention du formulaire) ; sans
  réseau, message « enregistrée sur cet appareil — pas encore en stock ».
- **Limite connue** : la liste des commandes et le formulaire se chargent EN LIGNE. La réception hors-ligne couvre
  donc la coupure PENDANT la saisie, pas un dépôt sans réseau dès l'ouverture de l'écran. Mettre les commandes
  engagées en cache local = P1 n°14 (« réception mobile »).
- **Audits** : `security-reviewer` — aucun critique/élevé ; corrigés : audit hors-ligne aussi détaillé qu'en
  ligne (lignes, quantités, prix), une réception synchronisée TARD n'écrase plus un coût plus récent, tests « id
  réutilisé » et « clé d'un autre compte ». `reviewer` PAS OK → corrigés : test e2e cassé (`RECEPTION` n'est plus
  « sans handler » → `PURCHASE_ORDER`, qui restera en ligne), **course en ligne ↔ sync** (la réception relue SOUS
  le verrou de commande, sinon faux rejet « surlivraison » — e2e concurrent : 3/3 en échec sans le correctif),
  convention d'audit unique (`offline` OU `alreadyRecordedOnline`, alignée sur la vente).
- **Preuve tranche D (2026-09-22)** : backend `lint:check` 0 · **82** unit · **363** e2e (26 suites, un seul
  passage) ; app analyze propre · **+301 ~43**. Contre-épreuves : reconnaissance en ligne, relecture sous verrou
  (3/3), coût non écrasé par une réception tardive.
**Prix modifiable en vente — décision MEDMEDBEN du 2026-09-22 (livrée, auditée)** — remplace l'ancien rejet
« prix changé pendant la coupure » :
- Le vendeur (comme l'admin) **modifie le prix d'une ligne** en vente (crayon, badge « Prix modifié ») ; plancher
  = **dernier prix d'achat** (serveur ET app, ligne nette de remise comprise → `PRICE_BELOW_COST`).
- **Le vendeur voit le coût d'achat** (`cost.read` ajoutée au rôle VENDEUR ; le coût est désormais gardé dans la
  base locale). Choix de MEDMEDBEN après l'audit : garder le coût secret tout en le prenant pour plancher le
  laissait deviner par essais.
- Hors ligne, **le prix affiché fait foi**. En ligne, une ligne NON modifiée doit être au tarif courant (sinon
  409 `SALE_TOTAL_CHANGED` : catalogue en retard). `SaleLine.tariffPriceHt` (migration additive + reprise) garde
  le tarif à côté du prix appliqué ; seules les lignes `priceEdited` sont tracées dans l'Historique.
- **Ni coût ni tarif** → `PRICE_NOT_DEFINED` : le produit ne se vend pas tant que l'admin ne lui a pas donné un
  prix — **validé par MEDMEDBEN le 2026-09-22**.
- **À REVOIR PLUS TARD (MEDMEDBEN, 2026-09-22)** : produit jamais réceptionné (coût inconnu) → le vendeur ne
  descend pas sous le plus bas de ses tarifs. Règle provisoire laissée en place ; à rediscuter (ex. prix
  minimum saisi par l'admin, ou coût saisi à l'import du stock initial).
- Audits : `security-reviewer` (2 élevés : coût révélé, vente à 0 ; 3 moyens : remise sous le coût, prix
  toujours envoyé en ligne, historique trompeur) et `reviewer` (même bloquant) → tout corrigé ou tranché.
- **Preuve (2026-09-22)** : backend `lint:check` 0 · **82** unit · **352** e2e (25 suites) ; app analyze propre ·
  **+300 ~43** ; **43 captures**. Contre-épreuves : plancher (3 tests), prix non modifié ≠ tarif en ligne, plancher
  sur le net (remise admin).


### ✅ P0 #11 HISTORIQUE / AUDIT — LIVRÉ ET AUDITÉ (2026-09-21 · **MEDMEDBEN**)
Spec §24. Chaque feature écrit déjà son journal DANS sa propre transaction (`writeAudit`) ; P0 #11 livre la
**lecture**, réservée à l'ADMIN. **Aucune migration** : `AuditLog` et ses index étaient complets.

**Plus aucune route au contrat 501.** L'audit était la dernière : `ApiContractModule` et `notImplemented` sont
supprimés, et le test « contrat figé → 501 » n'a plus d'objet. Le code d'erreur `NOT_IMPLEMENTED` reste (la
synchronisation s'en sert pour une opération sans handler).

**Backend** (`src/audit/`) — `GET /audit-logs` : ADMIN + `audit.read` + **`@RequireFreshAccess()`** — l'accès est
relu EN BASE, pas dans le seul jeton : un admin rétrogradé perd la vue du journal **immédiatement**, pas 15 minutes
plus tard. Filtres : type d'objet, objet précis, membre, action, période. Les jours `from`/`to` sont des jours
civils d'**Alger** (minuit à minuit), `to` inclus. Du plus récent au plus ancien, tri en liste blanche, nom de
l'auteur joint pour la lecture (« Système » quand c'est le serveur qui agit, ex. détection d'un vol de session).
**Aucune route d'écriture** : le journal est immuable par construction (règle 7), éprouvé (POST/PATCH/DELETE → 404).

**App** — `features/audit/`, destination **« Historique »** (ADMIN seul) : filtres objet / action / période
(7 jours par défaut, 30 jours, tout), vraie pagination « Afficher plus (N sur M) » — le journal grossit vite, une
page plafonnée aurait tronqué en silence (la leçon du planning). Le détail d'une entrée montre **champ par champ
ce qui a changé** (`auditChanges`, testé unitairement). Trois choix de lecture :
- **les montants, tracés en centimes, se lisent en dinars** — « Prix HT : 1 200,00 DA → 1 350,00 DA », jamais
  « 120000 ». La modification de prix est la première action sensible de la spec : la lire de travers serait une
  faute. Les quantités, tracées en chaînes, ne sont pas confondues (testé). Contre-épreuve : formatage retiré →
  deux tests échouent ;
- **les opérations de sécurité se lisent** : « Vol de session présumé : toutes les sessions coupées » au lieu de
  `REFRESH_TOKEN_REUSE_DETECTED` ;
- une création n'a pas d'« avant », une annulation pas d'« après » : on montre ce qui existe.

**Défaut ANTÉRIEUR révélé et corrigé : sur téléphone, des écrans étaient INACCESSIBLES.** Le menu « Plus » de la
coquille mobile était une colonne FIXE dans une feuille du bas. Avec « Historique », l'admin a 11 destinations :
les dernières sortaient de l'écran. Toutes les captures mobiles passant par « Plus » ont échoué d'un coup, ce qui
l'a révélé. Menu rendu défilant, et un test le garde sur un petit téléphone (360 × 640) : la DERNIÈRE entrée doit
s'ouvrir. **Contre-épreuve : colonne fixe → « RenderFlex overflowed by 144 pixels ».**

**Audits P0 #11 (2026-09-21)** — `reviewer` : **PAS OK** (2 bloquants) · `security-reviewer` : **NON CONFORME**
(1 important). Tout ce qui comptait est corrigé :
- **B1 — j'avais annoncé « les montants se lisent en dinars » : c'était FAUX pour une partie d'entre eux.**
  L'écart de caisse du rapport Z (`difference`, le chiffre le plus sensible de la clôture) restait en centimes,
  et les montants IMBRIQUÉS dans des lignes (prix des réceptions et des commandes, tarifs d'un produit)
  s'affichaient bruts, mêlés d'identifiants. L'affichage est désormais RÉCURSIF et reconnaît `difference`
  (celui d'un inventaire, une quantité en chaîne, n'est pas confondu). 2 tests.
- **B2 — course entre changement de filtre et « Afficher plus ».** La page de l'ANCIEN filtre s'ajoutait sous le
  NOUVEAU : le journal montrait des entrées hors du filtre affiché. Le filtre est mémorisé au départ de l'appel,
  la réponse périmée est ignorée. Test qui reproduit la course (page 2 retenue, filtre changé, page libérée).
  **Contre-épreuve : garde retirée → l'entrée de l'ancien filtre réapparaît.**
- **Important (sécurité) — `?page=1e308` : 500 sur TOUTES les listes du projet.** `page` n'avait pas de borne
  haute ; le décalage dépassait ce que Prisma accepte. Corrigé une fois dans le DTO de pagination PARTAGÉ
  (`@Max(1_000_000)`), éprouvé sur 4 listes et sur le journal. **Contre-épreuve : borne retirée → 500.**
- « Afficher plus » en échec n'était signalé nulle part : l'écran l'annonce, la liste chargée reste (testé) ;
  doublons de pagination par décalage éliminés (testé) ; refus d'accès vérifiés à la main par l'audit
  (compte désactivé, session révoquée, mot de passe à changer, sans jeton) désormais FIGÉS par un test.
- **Prévention pour la P0 #12** : `auditNewValue` devient OBLIGATOIRE dans le contrat des handlers de
  synchronisation, et le moteur ne retombe plus sur le payload BRUT du client — la P0 #12 va ajouter une
  dizaine de handlers ; un oubli aurait fait entrer des données client arbitraires dans le journal.
- **Une consigne que j'avais écrite FAUSSE, corrigée avant de te la transmettre** : j'avais noté dans
  `docs/DEPLOYMENT.md` qu'il suffisait de retirer les droits de modification sur le journal au rôle de
  l'application. Or l'infra n'a qu'UN rôle (`magasin_prod`), propriétaire de la base et exécutant des
  migrations : un propriétaire se rend à lui-même ce qu'on lui retire. Le document dit maintenant la vérité —
  **journal NON protégé au niveau de la base aujourd'hui** — et ce qu'il faut changer (deux rôles, deux URL).

**Contre-épreuves réellement exécutées** :
- `@RequireFreshAccess()` retiré → l'admin rétrogradé garde la vue du journal (le test échoue) ;
- garde du filtre retirée → l'ancienne page s'ajoute sous le nouveau filtre ;
- borne de `page` retirée → 500 sur 4 listes ;
- formatage des montants retiré → les centimes bruts réapparaissent (2 tests échouent) ;
- menu « Plus » non défilant → débordement de 144 px, dernière entrée inaccessible.

**Preuve finale (2026-09-21, après audits)** : backend `lint:check` **0** · **81** unit · **314** e2e (23 suites,
**un seul passage**) dont **8** historique ; app `flutter analyze` propre · **+275 ~43** dont **18** historique et 1
coquille mobile · **43** captures (42 : journal, 43 : détail d'une modification de prix).

**Non fait, tracé** : le journal n'est pas protégé AU NIVEAU DE LA BASE contre un `UPDATE`/`DELETE` direct (aucune
route ne le permet, mais un accès SQL le pourrait). Il faut séparer le rôle propriétaire (migrations) du rôle de
l'application — changement d'infra à décider, décrit dans `docs/DEPLOYMENT.md`. Ne jamais supprimer un compte en
base : la clé du journal est en `ON DELETE SET NULL`, ses entrées passeraient à « Système ». Pas d'export PDF/Excel du journal (P1 n°21) ; le filtre
par membre existe côté serveur mais pas dans l'écran.

### ✅ P0 #10 PLANNING HEBDOMADAIRE — LIVRÉ ET AUDITÉ (2026-09-21 · **MEDMEDBEN**)
Le stub 501 des tâches est remplacé par la vraie feature (`backend/src/planning/`,
`app/lib/features/planning/`). Spec §23. **Aucune migration** : `PlanningTask` était complet depuis la Phase 0.
Le stub de l'audit (P0 #11) partageait le fichier du planning : il vit désormais dans `src/audit/audit.controller.ts`.

**Qui fait quoi** (`docs/permissions.md`) : l'ADMIN planifie, modifie, réassigne et supprime ; chaque membre ne
voit et n'exécute **QUE ses tâches** — le serveur cloisonne, quel que soit le filtre envoyé. Une tâche d'un
collègue répond **404**, pas 403 : on ne confirme même pas qu'elle existe.

**Machine à états** `A_FAIRE → EN_COURS → TERMINEE`. `EN_RETARD` n'est **jamais stocké** : il est calculé
(`isLate`) à partir du **LENDEMAIN** de l'échéance — exactement la règle des ventes à crédit, sinon une tâche
due aujourd'hui passerait en retard dès 1 h du matin à Alger. Les jours (`scheduledFor`, `dueDate`) sont des
jours civils `AAAA-MM-JJ`, jamais des instants ; côté app ils restent des chaînes et ne passent par aucun
`DateTime` (un jour civil n'a pas de fuseau — le convertir le ferait glisser).

**Choix assumés** :
- **Résultat OBLIGATOIRE pour terminer** (spec §23 : « résultat ») — une tâche close sans résultat ne dit rien
  à qui l'a planifiée. On peut terminer sans avoir « commencé » : une tâche de cinq minutes n'a pas besoin
  de deux clics.
- **Suppression** par l'admin **seulement tant que personne n'a commencé** (une tâche entamée ou close a une
  histoire). Sans cette porte, une tâche créée par erreur restait visible par l'employé pour toujours.
- **Une tâche close ne se réécrit plus** (ni modification, ni seconde fin qui écraserait le résultat).
- **Aucune tâche confiée à un compte désactivé** : personne ne la verrait.
- **Transitions en COMPARE-AND-SWAP** (une requête conditionnée par le statut attendu) plutôt qu'un quatrième
  verrou `FOR UPDATE` copié-collé : même garantie (l'admin qui supprime pendant que le membre termine → un seul
  passe), une requête, rien à maintenir. Même motif que le changement de mot de passe.
- **Audit** : seuls les gestes de l'ADMIN (créer, modifier, supprimer). Démarrer et terminer sont le travail
  courant du membre, tracés dans la tâche elle-même (`completedAt`, `result`) — ils ne polluent pas la vue
  d'audit (spec §24, comme les ventes courantes). Testé.
- **Filtres qui se cumulent** : `status=A_FAIRE&late=true` = pas commencées ET en retard ; `status=TERMINEE&late=true`
  est refusé (contradictoire). Défaut que je me suis repris AVANT les tests : dans ma première version, `late`
  écrasait `status` en silence — exactement ce que la revue m'avait reproché sur l'inventaire.

**Routes** : `GET /planning-tasks` (filtres `status`, `open`, `late`, `assignedToId` — admin seul) ·
`GET /planning-tasks/:id` · `POST /planning-tasks` · `PATCH /planning-tasks/:id` · `DELETE /planning-tasks/:id` ·
`POST /:id/start` · `POST /:id/complete`. Écarts au contrat figé (qui n'avait que GET liste et POST) : tout le
reste est ajouté — le contrat ne permettait ni d'exécuter une tâche, ni de la corriger.

**Audits P0 #10 (2026-09-21)** — `reviewer` : **PAS OK** (4 bloquants) · `security-reviewer` : **NON CONFORME**
(1 important, 5 mineurs). Tout ce qui comptait est corrigé :
- **B1 — une tâche EN RETARD ne se réassignait pas.** L'app renvoyait tous les champs, dont l'échéance passée
  inchangée, que le serveur refusait. Et le sélecteur de date **plantait** (date initiale avant la première date
  permise). L'app n'envoie plus que les champs RÉELLEMENT modifiés (`planningChanges`, testé) et le sélecteur part
  d'aujourd'hui. **Contre-épreuve : bornage retiré → le test reproduit exactement le plantage.**
- **B2 — la liste perdait les tâches RÉCENTES.** Plafond de 200, tri du plus ancien au plus récent, tâches closes
  jamais retirées : en ~13 semaines, les nouvelles disparaissaient en silence. L'écran a désormais trois vues —
  **À faire** (ouvertes, le plus urgent d'abord), **En retard**, **Terminées** (la plus récente d'abord, nouveau tri
  `completedAt`) — et dit « N tâches affichées sur M » si une page est tronquée. Filtre serveur `open` ajouté.
- **B3 — test instable et message faux.** Suppression et fin simultanées pouvaient répondre « déjà terminée » pour
  une tâche supprimée. Quand le compare-and-swap ne touche rien, on RELIT pour dire la vraie raison : disparue ou
  passée à un autre → 404, sinon → 409.
- **B4 — un vrai trou dans le cloisonnement.** Entre la lecture et l'écriture, si l'admin réassignait la tâche,
  l'ancien titulaire pouvait encore la terminer (son résultat restait sur la tâche du nouveau). Le compare-and-swap
  d'un membre porte désormais aussi le PROPRIÉTAIRE (`assignedToId`).
- **Important (sécurité) — `"id": null` rendait 500, et PAS SEULEMENT ICI.** `@IsOptional()` laisse passer `null`
  sans rien valider ; l'id client atteignait Prisma sur **toutes** les routes de création. Corrigé une fois pour
  toutes (CONVENTIONS règle 1) par un décorateur PARTAGÉ `ClientGeneratedId` (`common/validation.ts`), appliqué
  aux **15 occurrences dans 12 DTO** : clients, fournisseurs, produits, emplacements, stock, ventes, achats,
  réceptions, transferts, inventaire, planning et **charges utiles de synchronisation**. Nouveau test
  `client-id.e2e-spec.ts` (fournisseurs, clients, produits, avec des corps par ailleurs VALIDES pour qu'aucune
  autre erreur ne masque le défaut). **Contre-épreuve : décorateur rendu permissif → les trois modules retombent en 500.**
- Mineurs traités : renvoi du même id avec un AUTRE contenu → 409 (contrat `assertSameMutation`/`runOnce`, comme
  partout, au lieu d'un 201 silencieux) ; **l'ADMIN qui démarre ou termine la tâche d'un autre laisse une trace**
  d'audit (`onBehalfOf`) — sans elle son résultat passait pour celui du membre ; un PATCH sans changement n'écrit
  plus de trace identique ; l'instantané d'audit porte `description` et `createdById` (une tâche supprimée se
  relit) ; `from`/`to` et `locationId` **retirés** (jamais utilisés par l'app, jamais prouvés).
- Relecture de mes propres captures : la fixture de capture ignorait la vue et montrait une tâche « Terminée »
  dans « À faire ». Corrigée : la capture montre ce que l'app montrera.

**Contre-épreuves réellement exécutées** :
- cloisonnement retiré → « chacun ne voit QUE ses tâches » échoue ;
- compare-and-swap retiré → « une tâche close ne se réécrit plus » échoue (le résultat était écrasé) ;
- décorateur d'id client rendu permissif → 500 sur fournisseurs, clients et produits ;
- bornage du sélecteur de date retiré → plantage `initialDate must be on or after firstDate`.

Non fait, tracé : le démarrage (EN_COURS) n'est pas daté (aucune colonne `startedAt`, et l'ajouter demande une
migration) ; la course admin-réassigne / membre-termine n'est pas éprouvée par un test DÉTERMINISTE (seul le cas
séquentiel l'est) ; un formulaire renvoyé après une suppression recrée la tâche ; ces corrections n'ont pas été
ré-auditées par les subagents — la preuve est la suite complète et les contre-épreuves ci-dessus.

**App** — `features/planning/` : destination **« Tâches »** (les 3 rôles, comme la spec mobile le nomme) ;
badge où **le retard prime sur le statut** ; l'admin filtre par membre et « en retard seulement », crée et
modifie par un panneau (membres ACTIFS seulement, jours au calendrier), supprime une tâche À FAIRE avec une
confirmation qui rappelle la trace d'audit ; le membre commence, puis termine dans un dialogue qui exige le
résultat. `isoDay` remonté des ventes vers `core/dates.dart` (partagé), `formatIsoDay` ajouté.
Captures **39** (planning de l'équipe, desktop), **40** (nouvelle tâche, desktop), **41** (fin de tâche, mobile).
Bémol noté : sur mobile, la barre de filtres de l'admin prend deux lignes.

**Preuve finale (2026-09-21, après audits)** : backend `lint:check` **0** · **81** unit · **306** e2e (22 suites,
**un seul passage**) dont **21** planning et **3** id client ; app `flutter analyze` propre · **+256 ~41** dont
**16** planning · **41** captures. Le test « contrat figé → 501 » visait `/api/planning-tasks` : reporté sur `/api/audit-logs`,
la DERNIÈRE route encore au contrat.

**Non fait, tracé** : pas de vue « semaine » en calendrier (les trois vues triées couvrent le besoin ; une
grille viendra si MEDMEDBEN la veut) ; pas de notification « tâche du
jour / en retard » (P1 n°16) ; le planning est **en ligne uniquement** (P0 #12) ; ordre des onglets mobiles
de la spec (`Accueil | Ventes | Stock | Tâches | Plus`) non appliqué — « Tâches » arrive après « Stock » dans
le menu, mais sur mobile il passe sous « Plus ».

### 🚧 P0 #9 INVENTAIRE — CODE LIVRÉ, AUDITS EN COURS (2026-09-21 · **MEDMEDBEN**)
Le stub 501 de l'inventaire est remplacé par la vraie feature (`backend/src/inventory/`,
`app/lib/features/inventory/`). Spec §22 : « comparer théorique ↔ physique ».

**Migration ADDITIVE `20260921013306_document_type_inventaire`** : `ALTER TYPE "DocumentType" ADD VALUE
'INVENTAIRE'` (numérotation `INV-AAAA-NNNNN` par le générateur unique). Rien d'autre à changer — le schéma
Phase 0 portait déjà `Inventory` + `InventoryLine` au complet.

**Trois temps, et UN SEUL touche le stock** :
1. **lancement** : les lignes sont créées, le théorique figé — c'est la feuille de comptage. Aucun mouvement.
2. **comptage** : le physique est saisi, reprenable (`done: false` garde EN_COURS, `done: true` clôt en
   TERMINE). Le théorique de la ligne est **RELU à cet instant** : c'est ce que le système croyait quand le
   compteur avait le produit en main, donc le seul théorique honnête pour l'écart. Aucun mouvement.
3. **validation (ADMIN SEUL)** : un mouvement `AJUSTEMENT_INVENTAIRE` par écart, **en DELTA** (règle 2 :
   jamais une quantité absolue). Le magasinier compte, il ne valide jamais — éprouvé par un 403.

**`INVENTORY_STALE_COUNT` — je m'étais trompé, les deux audits l'ont démonté.** J'avais refusé de valider
dès qu'une VENTE avait bougé le stock depuis le comptage, « pour ne pas l'écraser ». C'était faux : comme
l'ajustement est un **delta**, il ne peut rien écraser. Théorique 50, compté 47 → −3 ; une vente de 5 laisse
45 ; appliquer −3 donne **42**, exactement la vérité physique (47 comptés − 5 vendus). Pire, mon refus
créait une **impasse** : l'inventaire n'était plus ni validable (409) ni recomptable (un TERMINE ne se
recompte pas), et le message ordonnait un recomptage que l'API interdisait. Dans un magasin qui vend toute
la journée, c'était le cas NORMAL, pas le cas rare.
La garde est donc **restreinte à ce qu'elle protège vraiment** : un AUTRE inventaire a déjà corrigé ces
produits depuis ce comptage (deux inventaires qui se chevauchent appliqueraient deux fois le même écart).
Une vente ou une réception ne bloquent plus rien. Deux tests : la vente qui passe et donne 42, la double
correction refusée.

**Routes** (contrat 501 retiré, `InventoryModule` déclaré) : `POST /inventories` · `GET /inventories`
(filtres `status`, `pendingValidation`) · `GET /inventories/:id` · `POST /:id/count` · `POST /:id/validate`.

**Trois écarts assumés par rapport au contrat figé**, chacun pour une raison :
1. **`GET /inventories/:id` ajouté** : complète la lecture du contrat (liste seule). L'app ne s'en sert pas
   aujourd'hui — l'écran travaille sur l'objet de la liste, qui porte déjà les lignes.
2. **`SubmitCountDto.done`** : sans lui, un comptage ne pouvait jamais être déclaré terminé et la validation
   n'avait aucune porte d'entrée. Même motif que `prepare` des transferts.
3. **`CreateInventoryDto.productIds`** : un inventaire TOURNANT doit figer un théorique, donc connaître son
   périmètre au lancement. Aucun lien produit↔zone n'existe dans le schéma ; la liste explicite est la seule
   option qui n'invente rien. `zone` reste le libellé libre que le schéma prévoyait. COMPLET les refuse.

**Garde-fous, tous testés** : verrou `lockInventory` point d'entrée UNIQUE de toute écriture ; on n'inventorie
ni le transit ni une position (MAGASIN/DEPOT seuls) ; un produit étranger à l'inventaire est refusé ; un
inventaire TERMINE ne se recompte plus ; la validation exige TERMINE ; rejouée elle rend l'inventaire déjà
validé (aucun second ajustement) ; `clientMutationId` obligatoire au lancement ; tri et statut en liste
blanche (`constructor`/`toString` compris, cf. le défaut trouvé en P0 #8) ; chaque étape auditée
(CREATE → ADJUST → VALIDATE), la validation traçant le nombre de lignes ajustées.

**Audits P0 #9 (2026-09-21)** — `reviewer` : **PAS OK** (3 bloquants) · `security-reviewer` : **CONFORME**
sur le périmètre sécurité (0 critique, 0 important) mais **NON CONFORME** global (2 importants). Les deux
convergeaient ; tout est corrigé :
- **Bloquant/important : le garde-fou périmé et son impasse** → voir ci-dessus. Justifications, Swagger,
  message d'erreur, code d'erreur et commentaire de test réécrits : ils décrivaient une protection qui
  n'existait pas.
- **Important : un produit DÉSACTIVÉ portant du stock rendait l'inventaire entier non validable.** Le
  journal refuse toute sortie sur un produit inactif ; un écart négatif tombait dessus, et comme tout se
  joue dans une transaction, plus rien ne passait — le stock résiduel était gelé pour toujours, aucun autre
  chemin ne le soldant. Corrigé **de façon généralisée** dans `StockLedgerService` (CONVENTIONS règle 1) :
  les RÉGULARISATIONS (`INVENTORY` et `MANUAL`) ne sont plus bloquées par une désactivation — la
  déclaration de perte/casse souffrait du même défaut, elle est réparée du même coup. C'est exactement ce
  qu'exige l'invariant 4 (« testé avec l'entité désactivée »).
- **Bloquant : une règle tenue UNIQUEMENT par l'UI** (règle 1). L'écran refusait de terminer un comptage
  incomplet, le serveur l'acceptait : un inventaire pouvait finir « Ajusté » avec 499 lignes jamais comptées.
  Le serveur refuse désormais `done: true` tant qu'une ligne n'a pas de quantité.
- Ménage demandé par la revue : `pendingValidation` (jamais appelé, jamais testé, et il écrasait
  silencieusement `status`) et `CountLineDto.note` (mort de bout en bout) **supprimés** ; action d'audit du
  comptage `ADJUST` → `UPDATE` (il n'ajuste rien, le journal se lisait à l'envers) ; garde `completedAt`
  nul passée en fail-closed ; motif de quantité du DTO commenté (il refuse le négatif à dessein, ne pas le
  « factoriser ») ; tests ajoutés pour le produit dupliqué, l'état vide et l'état erreur de l'écran, et le
  libellé « Reprendre le comptage ».
- Justification corrigée : `GET /inventories/:id` n'est PAS appelé par l'app (l'écran travaille sur l'objet
  de la liste, qui porte déjà les lignes) — la route reste, gardée et testée, mais ce n'était pas la raison.
- **Point laissé ouvert, assumé** : le masquage du théorique avant comptage est **cosmétique**. L'API le
  renvoie sur toutes les lignes, et le magasinier a de toute façon accès à l'écran Stock. C'est un
  garde-fou d'ergonomie, pas de sécurité. À trancher si tu veux un comptage réellement aveugle.

**Contre-épreuves réellement exécutées** :
- verrou retiré → « deux validations SIMULTANÉES » applique l'ajustement **deux fois** (stock à 38 au lieu
  de 44) ;
- exception de régularisation retirée → « produit DÉSACTIVÉ » échoue (stock gelé) ;
- garde du comptage incomplet retirée → « comptage INCOMPLET » échoue.

**App** — `features/inventory/` : destination « Inventaire » (ADMIN|MAGASINIER + `inventory.create`) ; liste
avec avancement puis écarts (« 1 écart(s) sur 2 produit(s) · tournant · Zone B »), badges **En cours /
À valider / Ajusté** ; lancement (lieu, type complet/tournant, zone, produits cochés) ; comptage reprenable.
**Choix d'écran assumé** : le théorique n'est PAS pré-rempli ni affiché avant le premier comptage — afficher
la réponse attendue est le meilleur moyen d'obtenir un comptage complaisant. Il apparaît ensuite, à côté de
l'écart. La validation demande une confirmation qui annonce l'effet réel (« le stock sera corrigé d'autant,
chaque correction laissera un mouvement daté à ton nom »). Captures **36** (liste desktop), **37** (comptage
mobile), **38** (écarts desktop).

**Preuve finale (2026-09-21, après audits)** : backend `lint:check` **0** · **81** unit · **282** e2e
(20 suites, **un seul passage**) dont **18** inventaire ; app `flutter analyze` propre · **+240 ~38** dont
**13** inventaire · **38** captures. Le test « contrat figé → 501 » visait `/api/inventories` : reporté sur
`/api/planning-tasks`.

**Non fait, tracé** : `InventoryLine.note` est alimentée par le comptage mais aucun écran ne l'affiche ;
l'inventaire est **en ligne uniquement** (pas de handler de sync — P0 #12) ; pas d'export PDF/Excel des
écarts (P1 n°21) ; aucun statut d'abandon (la machine à états figée n'en prévoit pas : un inventaire
délaissé reste EN_COURS).

**Relevé par l'audit sécurité, HORS feature, à toi de trancher** : `.claude/settings.json` autorise
`Bash(cp .env.example .env)` et `Bash(cp .env.minio-root.example .env.minio-root)` — deux commandes qui
**écrasent sans confirmation un `.env` local renseigné**. Les variantes `*.reviewtmp` suffisaient. Je n'y
touche pas : ce sont tes garde-fous, et le harnais m'interdit de modifier mes propres permissions.

### 🚧 P0 #8 TRANSFERTS MAGASIN ↔ DÉPÔT — BACKEND LIVRÉ (2026-09-21 · **MEDMEDBEN**)
Le stub 501 des transferts est remplacé par la vraie feature (`backend/src/transfers/`). **Aucune migration** :
le schéma Phase 0 portait déjà `Transfer` + `TransferLine` au complet (y compris `shippedQuantity`).

**Le stock ne bouge qu'à DEUX moments, jamais à la demande ni à la préparation** (règle 2, tout par
`StockLedgerService`) :
- **expédition** : DÉPÔT − préparé (`TRANSFERT_SORTIE`), TRANSIT + préparé (`TRANSFERT_ENTREE`) ;
- **réception** : TRANSIT − expédié, MAGASIN + reçu, et **l'écart RETOURNE au dépôt** (mouvement commenté
  « écart de transfert »). Décision : le transit ne porte aucune projection déclarable en perte — y laisser
  du stock le gèlerait pour toujours. Rendu au dépôt, le manquant se constate par une déclaration de perte.
- Conséquence tenue : **le produit n'est vendable au magasin qu'APRÈS réception** (spec §17), éprouvé par un test.

**Routes** (contrat 501 retiré, `TransfersModule` déclaré) : `POST /transfers` · `GET /transfers` (filtres
`status` — statut exact ou `EN_COURS` — et `mine`) · `GET /transfers/:id` · `POST /:id/accept` ·
`POST /:id/prepare` · `POST /:id/ship` · `POST /:id/receive` · `POST /:id/cancel`.

**Cinq écarts assumés par rapport au contrat figé** (les stubs ; aucun artefact OpenAPI versionné
n'existe, donc aucun client généré n'est cassé), chacun pour une raison :
1. **`POST /:id/accept` ajouté.** Sans lui, `ACCEPTEE` et `EN_PREPARATION` étaient deux valeurs d'enum mortes
   alors que `docs/plan.md` fige la machine à états. `accept` = « le dépôt s'en charge » ; `prepare` avec
   `done: false` = préparation en cours reprenable (EN_PREPARATION), `done: true` = PREPAREE.
2. **`fromLocationId` / `toLocationId` deviennent facultatifs.** Le périmètre est 1 magasin + 1 dépôt : le
   serveur les résout (DEPOT actif → MAGASIN actif) et refuse tout identifiant d'une autre espèce — un
   transfert n'inverse pas le sens du flux. Une liste déroulante de moins à se tromper côté app.
3. **`GET /transfers` est gardé par les RÔLES seuls** (les 3). Le stub exigeait `transfer.request`, que le
   **magasinier n'a pas** : la route aurait répondu 403 à celui qui prépare. Aucune permission existante
   n'est commune aux trois rôles et en inventer une dépasserait `docs/permissions.md`.
4. **`clientMutationId` passe d'optionnel à OBLIGATOIRE** à la création (règle 8) : une demande renvoyée
   après une coupure ne doit pas devenir deux demandes. Un appelant écrit sur le stub reçoit 400.
5. **`POST /:id/cancel` exige un corps `{ status }`** (`REFUSEE` | `ANNULEE`) alors que le stub n'en
   prenait aucun : c'est la seule façon de distinguer « le dépôt ne suivra pas » de « le demandeur
   renonce », que la matrice sépare. Un appelant écrit sur le stub reçoit 400.

**Matrice appliquée à la lettre** (`docs/permissions.md`) : le vendeur demande et réceptionne, le magasinier
accepte/prépare/expédie, le refus (`REFUSEE`) vient du dépôt (ADMIN|MAGASINIER), l'annulation (`ANNULEE`) de
l'ADMIN **ou du vendeur auteur de la demande** — un autre vendeur reçoit 403.

**Garde-fous, tous testés** : verrou de ligne `lockTransfer` (`SELECT … FOR UPDATE`) point d'entrée UNIQUE de
toute transition, comme `lockOrder` pour les commandes ; surpréparation et surréception refusées ; expédition
à vide refusée (« refusez la demande ») ; plus d'annulation après expédition (règle 7) ; pas de double
réception ; `clientMutationId` obligatoire à la demande (renvoi identique → même demande, autre contenu → 409) ;
tri en liste blanche ; statut de filtre inconnu → 400 ; produit désactivé → plus de demande possible ;
chaque étape auditée avec son auteur et l'avant/après.

**Corrigé dans le journal de stock partagé** (`StockLedgerService`, règle 1 de CONVENTIONS — un invariant se
corrige à l'endroit UNIQUE) :
- **Un produit désactivé pendant qu'un transfert roule bloquait sa réception** : la sortie du TRANSIT était
  refusée comme une vente, et la marchandise restait coincée sans aucun chemin de régularisation. La règle
  « produit désactivé = plus de sortie » ne s'applique plus au TRANSIT, qui ne porte pas de stock vendable
  mais de la marchandise déjà partie. Contre-épreuve : exception retirée → le test échoue.
- `StockMovement.sourceLocationId` / `destinationLocationId` sont enfin **renseignés** (le schéma Phase 0 les
  prévoyait « pour la traçabilité d'un transfert » et rien ne les remplissait).

**Contre-épreuves réellement exécutées** :
- verrou retiré → « expédition et refus SIMULTANÉS » laisse passer **les deux** (200/200 au lieu de 200/409) ;
- exception TRANSIT retirée → « produit désactivé : un transit en cours arrive quand même » échoue.

**App** — `features/transfers/` : destination « Transferts » (proposée à qui tient un bout du flux) ;
liste avec statut, priorité et AVANCEMENT lisible (« préparé 36 sur 40 demandés ») ; formulaire de demande
(priorité, lignes, commentaire, clé d'intention stable) ; un seul écran de comptage partagé par la
préparation et la réception (le plafond de l'étape précédente est annoncé ET validé avant l'envoi) ;
bouton « Enregistrer en cours » pour une préparation reprise plus tard ; confirmation avant expédition
(« ne s'annule plus ») ; dialogue « Voir les lignes » (demandé / préparé / expédié / reçu).
**Défaut trouvé en relisant les captures et corrigé** : un transfert reçu AVEC ÉCART portait un badge vert
comme un transfert nickel — l'écart est pourtant le fait à remarquer. Badge « Reçue · écart » en ton
d'alerte et mention « le manquant est rentré au dépôt » (2 tests, dont un qui vérifie qu'une réception
complète reste un simple « Reçue »). Captures **32** (liste desktop), **33** (demande mobile),
**34** (préparation mobile), **35** (réception desktop).

**Preuve finale (2026-09-21, après audits)** : backend `lint:check` **0** · **81** unit · **264** e2e
(19 suites, **un seul passage**) dont **15** transferts ; app `flutter analyze` propre · **+227 ~35** dont
**17** transferts · **35** captures produites. Le test « endpoint au contrat figé → 501 » de `auth.e2e-spec.ts` visait
`/api/transfers` : reporté sur `/api/inventories`, encore au contrat.

**Audits P0 #8 (2026-09-21)** — `reviewer` : **MERGE POSSIBLE**, aucun bloquant ; `security-reviewer` :
**NON CONFORME** (0 critique, 1 important, 3 mineurs). Tout ce qui comptait est corrigé :
- **Important (sécurité) : `?status=constructor` rendait 500.** `status in TransferStatus` traverse la
  chaîne de PROTOTYPES : `constructor`, `toString`, `valueOf` passaient la garde (≤ 20 caractères, donc le
  DTO ne les filtrait pas) et atteignaient Prisma comme valeur d'énum → `PrismaClientValidationError`, que
  le filtre HTTP ne sait pas traduire. Liste blanche RÉELLE (`Object.values(...).includes(...)`), et le test
  couvre désormais les trois. **Contre-épreuve : `in` remis → le test échoue** (« Invalid value for argument
  `status` »). Seul endroit du backend qui utilisait ce motif.
- **Mineur généralisé aux RÉCEPTIONS (CONVENTIONS règle 1)** : `POST /receptions` ne bornait pas
  `locationId` au type d'emplacement — un magasinier pouvait réceptionner **dans le TRANSIT**, où le stock
  se serait retrouvé gelé (aucune perte ne s'y déclare). Même garde MAGASIN/DEPOT que le stock initial d'un
  produit et que la déclaration de perte, plus un e2e. Ce n'était pas la P0 #8, mais c'est le même
  invariant : il valait mieux le fermer tout de suite.
- **Chemin UI mort trouvé par la revue** : l'action « Accepter la demande » n'était tapée par AUCUN test
  (le motif exact du bloquant de la P0 #7, en plus petit). Deux tests ajoutés : le dépôt accepte, et une
  demande déjà acceptée ne se ré-accepte pas.
- Exception TRANSIT **resserrée** sur `operationType === 'TRANSFER'` : une future opération sur le transit
  (ajustement d'inventaire de la P0 #9) n'en héritera pas en silence.
- Assertions ajoutées : `sourceLocationId`/`destinationLocationId` du mouvement d'écart (la seule partie non
  éprouvée de ma modification du journal), et emplacement d'une autre espèce → 422 (le sens du flux ne
  s'inverse pas).
- Les deux audits confirment que l'exception TRANSIT est **étanche** : les cinq appelants du journal ont été
  passés en revue, aucun ne peut produire une sortie négative au transit hors d'un transfert.

**Non fait, tracé** : `TransferLine.note` (colonne du schéma Phase 0) n'est alimentée par rien, comme
`ReceptionLine.note` ; le transfert est **en ligne uniquement** (`MutationType.TRANSFER` n'a pas de handler
de synchronisation — c'est la P0 #12) ; pas de bon de transfert PDF (P1 n°21c) ; `TransferListQueryDto.q`
est hérité de la pagination commune et ignoré par la liste (comme sur les réceptions) ; `TransferDto`
n'expose pas `acceptedAt`/`refusedAt`/`cancelledAt`, que le schéma remplit — l'app n'en a pas besoin ;
les états Erreur/Hors-ligne de l'écran et la branche « 409 → on relit la liste » ne sont pas couverts par un
test widget.

**Suite naturelle de l'écart, à trancher par MEDMEDBEN (relevé par la revue, non fait)** : le manquant
rentre au dépôt et y redevient vendable, alors qu'il n'existe peut-être plus — seul le commentaire du
mouvement le dit. Le prolongement sans rien inventer serait de créer, dans la MÊME transaction, une
`StockLossDeclaration` **EN_ATTENTE** au dépôt pour le manquant (mécanisme existant depuis la décision du
2026-09-14 : l'admin valide, le stock part). À faire si tu valides le principe.

**À confirmer par MEDMEDBEN** : l'écart de réception rendu au DÉPÔT (et non laissé en transit) est une
décision que j'ai prise seul faute de règle écrite — dis-moi si tu préfères autre chose.

⚠️ **Piège machine** : l'outil de captures a échoué DEUX fois sur une `FileSystemException` en écrivant
un PNG, puis est repassé vert sans rien changer — un verrou de fichier du poste (explorateur, antivirus),
pas le code. Si ça arrive, relancer avant de chercher un bug.

**Reste à faire (dans l'ordre)**
1. **Relecture humaine des 31 captures** par MEDMEDBEN (seul point qu'aucun agent ne peut faire à sa place).
2. Rejouer le build APK release une fois le NDK Android réinstallé sur le poste.
3. Puis **P0 #8 Transferts magasin↔dépôt**, ensuite #9 Inventaire, #10 Planning, #11 Historique,
   #12 raccordement hors-ligne des opérations (aujourd'hui un seul handler de sync sur douze).
- **Avant production (tracé, non fait)** : NestJS 11 (vulnérabilités `npm audit`), `backend/Dockerfile` + `.dockerignore`,
  MinIO non exposé + utilisateur dédié, signature Android release.
- Autres points de la revue encore ouverts : quantité décimale au panier (vente au mètre), note de commande effacée en
  modification, méthode « VIREMENT » forcée hors caisse, listes app limitées à une page, localisation FR des widgets.

## Phase actuelle
`Phase 0` **TERMINÉE**. **FEATURE P0 #1 — Auth + utilisateurs : CLOSE le 2026-09-14** (écrans validés par
MEDMEDBEN ; seul le build Windows reste bloqué par un prérequis MACHINE, voir point 6).
En cours : **FEATURE P0 #2 — Produits + catégories + emplacements + codes-barres**.

## Dernier relais — 2026-09-13 · **MEDMEDBEN** reprend (point 1 soldé, suite en cours)

## Relais précédent — 2026-09-11 · **Ratybox** (session Claude Opus 5) · arrêtée à la demande

### ✅ FAIT ET PROUVÉ (tout est committé et poussé sur `develop`)
- **Outillage aligné** : Flutter **3.44.8** / Dart 3.12.2 (révision `058e0af2c2`, celle de
  MEDMEDBEN). Node 22 : `export PATH="/opt/homebrew/opt/node@22/bin:$PATH"` sur le Mac.
- **1er tour d'audits** : `security-reviewer` **NON CONFORME** (1 critique, 4 importants,
  11 mineurs) et `reviewer` **PAS OK** (3 bloquants, 17 à corriger, 17 suggestions) →
  **tout corrigé, un test par correctif** :
  - backend `d7c6c95` : compte désactivé refusé partout (C1), `trust proxy` (I1), accès relu en
    base sur `/users` (`FreshAccessGuard`, I4), dernier admin sous verrou (M1), identifiants
    normalisés et bornés (M2), permissions ADMIN non attribuables à la carte (M3),
    change-password atomique et audité (M4), quota change-password (M5), logout public (M6),
    config validée au démarrage (M8), filtre P2002→409 / 429→`RATE_LIMITED`, dédoublonnage.
  - app `ae8c16e` : file de mutations liée à son auteur (Drift v2, I2), « tout déconnecter » qui
    ne ment plus (I3), HTTPS imposé en release (M7), Android `allowBackup=false` + INTERNET (M9),
    rôles cumulés préservés (M10/B2), permissions à la carte dans le formulaire (B3), structure
    CONVENTIONS (C11), Danger/un seul primaire/focus/zoom texte/panneau latéral (C12-C16),
    thème par utilisateur, points de rupture 768/1180 avec rail, pagination « Afficher plus ».
- **Vérification visuelle** `360a488` : 11 écrans rendus avec les vraies polices (desktop,
  tablette, mobile, sombre/clair) → 2 défauts trouvés et corrigés (boutons pas en Archivo —
  Segoe UI sous Windows ; bande d'ombre du panneau). Outil :
  `cd app && flutter test test/tools/screen_captures_test.dart --dart-define=CAPTURE_OUT=<dossier>`.
  Backend réel démarré et testé au `curl` (health, 401/400 codés, logout public, refus de
  démarrer avec la clé JWT d'exemple).
- **2e tour (contre-audits)** — `security-reviewer` : **NON CONFORME** (1 important N1 + 9 mineurs) ;
  `reviewer` : **PAS OK** (1 bloquant N1-revue + 3 à corriger). Déjà corrigé (commit `c3333c7`,
  **sans tests dédiés encore**) : N1-sécu (token lié à sa session `sid` + `FreshAccessGuard`
  exige session vivante et refuse `mustChangePassword` en base — couvre aussi N2-revue), N2
  (UUID canonique, `CanonicalUuidPipe`), N3 (logout allDevices exige une session valide), N4
  (change-password en compare-and-swap), N5 (`$executeRaw` paramétré), N10 (quota de connexion
  par IP+identifiant, `TRUST_PROXY_HOPS` ≤ 2).
- Docs mises à jour : `CONVENTIONS.md` (structure Flutter clarifiée, règles UI/audit/sécurité —
  **à valider par MEDMEDBEN**), `docs/permissions.md`, `docs/context.md` (journal 2026-09-11),
  `docs/DEPLOYMENT.md`, `docs/plan.md` (checklist P0 #1).

### Preuves réelles (dernière exécution, 2026-09-11)
```
backend $ npx tsc --noEmit -p tsconfig.json   → aucune erreur
backend $ npm test                            → Test Suites: 8 passed · Tests: 55 passed
backend $ npm run test:e2e                    → Test Suites: 4 passed · Tests: 76 passed
app     $ flutter analyze                     → No issues found!
app     $ flutter test                        → +142 ~11 (11 ignorés = outil de captures)
app     $ flutter build windows --release     → "build windows" only supported on Windows hosts
```

### ⚠️ Pièges pour MEDMEDBEN après `git pull`
- Le backend **refuse de démarrer** si `JWT_ACCESS_SECRET` vaut la valeur d'exemple ou fait moins
  de 32 octets → régénérer : `openssl rand -base64 48` dans `backend/.env`.
- `TRUST_PROXY_HOPS` : 0 en dev (défaut), 1 en prod ; valeur > 2 refusée au démarrage.
- Les anciens access tokens (sans `sid`) sont refusés sur `/users` (401) : l'app se rafraîchit
  toute seule ; en test manuel, se reconnecter.
- Drift passe en **schéma v2** (colonne `authorUserId`) : migration automatique au lancement.
- `backend/generated/` (dossier mort, gitignoré) : toujours à supprimer à la main sur le poste Windows.

### ⛔ CE QU'IL RESTE À FAIRE POUR CLORE LA P0 #1 (reprise ICI, dans cet ordre)
1. ✅ **FAIT (2026-09-13, MEDMEDBEN)** — tests e2e dédiés aux correctifs `c3333c7` :
   `backend/test/session-hardening.e2e-spec.ts` (12 tests : N1 ×6, N2, N3 ×3, N4, N10) +
   `TRUST_PROXY_HOPS=3` refusé dans `src/common/env.spec.ts`. **Contre-épreuve** : le correctif
   N4 retiré, son test échoue → le test protège réellement. Preuve :
   `npm test` → 55 passed · `npm run test:e2e` → 5 suites, **88 passed** · `tsc` OK.
   > ⚠️ Piège machine Windows : le port 5432 peut être pris par un AUTRE projet
   > (`infinit-school-postgres-1`) → « Authentication failed for `dev` ». Ne pas couper ses
   > conteneurs : lancer le nôtre sur 5433 avec un override local non commité
   > (`ports: !override ["127.0.0.1:5433:5432"]`) et exporter
   > `DATABASE_URL=postgresql://dev:dev@localhost:5433/gestion_magasin_dev?schema=public`.
2. ✅ **FAIT (2026-09-13, MEDMEDBEN)** — restes mineurs du contre-audit sécurité, chacun testé
   ET contre-éprouvé (correctif retiré → test en échec) :
   - N6a : commentaire corrigé (`app_database.dart`) — `authorUserId` est une étiquette locale,
     pas une preuve d'auteur.
   - N7 : `logoutAllDevices` traite `revoked < 1` comme un échec, session locale conservée
     (`auth_controller_test.dart`).
   - N8 : `DioClient.awaitPendingRefresh()` attendu par `logout`/`logoutAllDevices` ; `_performRefresh`
     n'enregistre les tokens neufs que si le stockage contient encore le token utilisé, sinon
     ferme la session neuve côté serveur (`dio_client_test.dart`, 2 tests).
   - N9 : `android:dataExtractionRules` → `res/xml/data_extraction_rules.xml` (tout exclu en
     `cloud-backup` ET `device-transfer`), vérifié dans `android_manifest_test.dart`.
   - ⏳ **N6b reste un PRÉREQUIS, pas encore dû** : à faire AVANT de brancher réellement la sync
     dans l'app (`_inFlight` par auteur dans `sync_engine.dart` + `authorUserId` dans le lot, le
     serveur répond `NON_TRAITEE` s'il diffère du porteur du token). La sync n'est pas encore
     déclenchée par un écran.
   Preuve : `flutter analyze` → No issues found! · `flutter test` → **+146 ~11** All tests passed.
3. ✅ **TRANCHÉ ET FAIT (2026-09-13, MEDMEDBEN)** — bloquant N1 de la contre-revue : **cumul par
   RÔLES, suppression des permissions « à la carte »** (option b). Voir `docs/permissions.md` et le
   journal de `docs/context.md`.
   - backend : `extraPermissions` retiré des DTO (désormais refusé en 400), `assertGrantable`,
     `ADMIN_ONLY_PERMISSIONS` et `PERMISSION_NOT_GRANTABLE` supprimés ; `resolvePermissions` ne lit
     plus que les rôles ; `adminOnly` retiré du catalogue.
   - app : section « Permissions supplémentaires », `grantableFor`, `PermissionCatalog` et badge
     « +N permissions » supprimés ; le formulaire cumule en cochant plusieurs rôles.
   - tests : e2e « le champ n'existe plus → 400 », « une permission directe résiduelle en base
     n'accorde plus RIEN » (dont `supplier.read` au vendeur), « cumuler = union des rôles, tracé » ;
     widget « cocher 2 rôles envoie les 2 rôles ».
   Preuve : backend 55 unitaires · **88 e2e** · tsc OK ; app analyze propre · **146** tests.
4. ✅ **FAIT (2026-09-13, MEDMEDBEN)** — contre-revue « à corriger » :
   - N3-revue : `app/test/auth_api_test.dart` réécrit avec le VRAI `DioClient` + `MemoryTokenStore` ;
     nouveau test : un 401 sur logout ne déclenche aucun refresh ni fin de session.
   - S3 : Swagger documente le 403 `SELF_MODIFICATION_FORBIDDEN` (PATCH) sur
     `users.controller.ts` (le 422 `PERMISSION_NOT_GRANTABLE` a disparu avec le point 3).
   - S9 : `sync_api.dart` passe par `guardApi()`.
   - S14 : `login_screen.dart` — `autocorrect:false`, `enableSuggestions:false` sur les 2 champs.
   - S16 : dialogue « déconnecter tous les appareils » — réserve des 15 min écrite en clair.
   - Suggestions non bloquantes s1-s12 : **non traitées** (listées plus bas, à reprendre en
     repassant sur ces fichiers).
   Preuve : app analyze propre · **146** tests · backend 55 unitaires · **88** e2e · tsc OK.
5. ✅ **FAIT (2026-09-14, MEDMEDBEN)** — audits finaux relancés, puis TOUT corrigé :
   - `security-reviewer` : **CONFORME** (7 points vérifiés) + 3 mineurs, corrigés, chacun testé ET
     contre-éprouvé (correctif retiré → test en échec) :
     - mineur 1 : course refresh / révocation — la session neuve pouvait survivre à une révocation
       concurrente. Verrou consultatif PAR COMPTE (`lockUserSessions`) pris par la rotation et par
       `revokeAllForUser` (e2e « révocation lancée PENDANT une rotation »).
     - mineur 3 : un vieux token révoqué permettait de déconnecter la victime indéfiniment.
       Migration ADDITIVE `refresh_token_revoked_reason` (`RefreshToken.revokedReason`) : seul un
       token remplacé par ROTATION et non expiré déclenche la cascade « vol » ; logout, reset,
       révocation, reconnexion ou expiration → simple 401 (2 e2e).
     - mineur 2 (app) : `DioClient.beginSessionClose()/endSessionClose()` — aucune rotation ne
       démarre pendant une déconnexion (`dio_client_test.dart`).
   - `reviewer` : **PAS OK, aucun bloquant**, 5 points, tous corrigés :
     1. catalogue de permissions devenu mort → route, service, DTO et tests supprimés ;
     2. import `IsIn` inutilisé, lignes vides, test « permission inconnue » redondant supprimé,
        libellés Swagger « rôles/permissions » → « rôles » ;
     3. docs contradictoires réalignées : `spec-fonctionnelle.md` §2, `CLAUDE.md` (rôles), `plan.md`,
        `permissions.md`, `tasks.md` — conformément à la décision de MEDMEDBEN (cumul par rôles) ;
     4. N7 : l'exception n'invente plus le code `REFRESH_TOKEN_INVALID` (message « Session expirée »
        contradictoire) — test sur `userMessage` et `requiresRelogin` ;
     5. preuve e2e sur une vraie route : permission directe résiduelle → `GET /api/suppliers` 403.
   - suggestion appliquée : `awaitPendingRefresh` ne propage plus l'échec d'une rotation.
   Preuve backend : tsc OK · lint propre sur les fichiers touchés · **55** unitaires · **89** e2e.
   Preuve app : `flutter analyze` → No issues found! · `flutter test` → **+147 ~11** All tests passed.
   > ⚠️ **DISQUE `C:` SATURÉ (2026-09-14)** : le poste Windows est tombé à **0 Mo libre** pendant la
   > session — les tests Flutter échouaient au chargement (« Espace insuffisant sur le disque »,
   > errno 112), sans rapport avec le code. Seuls les caches temporaires `%TEMP%lutter_tools.*`
   > (506 Mo, régénérables) ont été supprimés ; il reste ~430 Mo. **Libérer de l'espace est urgent**
   > (Docker/PostgreSQL, compilation, build Windows) — action MEDMEDBEN.
6. ⏳ **Poste Windows — prérequis machine, non contourné** (re-vérifié 2026-09-14 : `atlstr.h` ABSENT, 2,3 Go libres) : `flutter build windows --release` (prérequis : composant VS
   `Microsoft.VisualStudio.Component.VC.ATL` + espace sur `C:`) — le noter ici sans contournement.
7. ✅ **FAIT (2026-09-14)** — écrans **validés par MEDMEDBEN** (« ça me va » ; une version améliorée de
   l'UI sera fournie plus tard, à appliquer en apparence seulement). Captures régénérées le 2026-09-14
   sur le poste Windows (11 écrans, `flutter test test/tools/screen_captures_test.dart
   --dart-define=CAPTURE_OUT=<dossier>`), relues par l'agent : conformes AMPÈRE, rôles cumulés,
   plus de section permissions. Un espace résiduel du formulaire mobile a été corrigé (`df214e4`).
   Ancien texte :  (captures via l'outil ci-dessus) → cocher dans `docs/plan.md`.

Suggestions non bloquantes de la contre-revue (à traiter quand on repasse sur ces fichiers) :
course recherche/`loadMore` (`users_controller.dart`) ; rayons/marges desktop dans
`user_form.dart` et `profile_screen.dart` ; liste mobile en lignes `lineSoft` plutôt qu'en cartes ;
dialogue avant déconnexion à assumer comme exception I2 ; calcul des changements du formulaire à
déplacer dans `application/` avec tests unitaires ; toast d'édition dupliqué ;
`catch` limité à `ApiException` dans `profile_screen.dart` / `user_actions.dart` ; typer
`PERMISSION_DESCRIPTIONS` ; base de test e2e dédiée (le helper désactive les vrais admins de la
base de dev le temps d'un test) ; constantes pour les `operation` d'audit ; panneau latéral qui se
ferme au clic extérieur (perte de saisie).

### 🚧 P0 #2 EN COURS — 2026-09-14 · **MEDMEDBEN** — backend + app faits et prouvés, audits en cours
Fait (committé) :
- `backend/src/common/barcode/barcode.ts` : clé GS1, EAN-13 interne `20`+séquence+clé, contrôle de clé
  des GTIN saisis (8/12/13/14), codes alphanumériques acceptés (64 max). **5 tests unitaires verts.**
- Migration ADDITIVE appliquée (`migrate deploy`) :
  `prisma/migrations/20260914120000_product_internal_barcode_seq` (CREATE SEQUENCE).
- Produits (`products.service.ts`) : liste `{data, meta}` (q nom/SKU/marque/code, `categoryId` avec
  sous-catégories, `includeInactive`, tri whitelisté), détail, recherche par code-barres, création
  (id client, code généré si absent, SKU unique sans la casse, rattachements contrôlés → 422),
  PATCH (sku/barcode corrigeables, `null` retire un rattachement, `isActive` exige `product.disable`),
  audit CREATE/UPDATE dans la transaction. `setPrice` reste 501.
- Catégories (`catalog.service.ts`) : liste plate, création, **PATCH** ; 2 niveaux ; nom unique par
  parent sans la casse sous verrou consultatif.
- Emplacements (`locations/` sorti du module contrat) : liste, création EMPLACEMENT seulement (rattaché
  au dépôt, code `A-02-04-03` et nom dérivés), **PATCH** (EMPLACEMENT seulement).
- `GET /pricing/tiers`, `GET /pricing/tax-rates`.
- `GET /catalog/changes?cursor=&limit=` : curseur opaque `(updatedAt,id)` par type, inactifs compris,
  `hasMore`, lignes servies après 5 s de stabilisation (`CATALOG_SETTLE_MS`, limite notée `ponytail:`).
- `backend/test/catalog.e2e-spec.ts` : **27 tests** (génération concurrente, code squatté, clé fausse,
  matrice 3 rôles, catégories concurrentes, emplacements, atomicité audit, delta paginé au même instant).
Preuve : `tsc` OK · lint propre sur les fichiers touchés · `npm test` → **9 suites, 60 passed** ·
`npm run test:e2e` → **6 suites, 116 passed**. Contre-épreuve : saut du code interne squatté retiré → test en échec.
- Test instable corrigé (`users-audit` « deux admins qui se retirent MUTUELLEMENT ») : le perdant peut
  recevoir **401** (sa session vient d'être révoquée par la désactivation, lue en parallèle du compte) —
  refus correct, le test acceptait seulement 403/409.
> ⚠️ **Docker réinitialisé le 2026-09-14** : le disque de données Docker a été recréé (images, conteneurs,
> volumes perdus — dont `infinit-school-*`). Base de dev repartie de zéro sur **5432** (`migrate deploy` +
> `npm run seed`). Si Docker Desktop refuse de démarrer (« running com.docker.build: exit status 1 ») :
> tuer le `com.docker.build.exe` orphelin, puis relancer Docker Desktop.
**App — FAITE (commit `391d545`)** :
- Drift **schéma v3** : table unique `CatalogEntries` (ressource JSON + colonnes de tri/recherche),
  migration v2→v3 testée.
- `features/catalog/` : `data/` (modèles freezed, `CatalogApi`, `CatalogRepository` : `pull()` paginé,
  chaque page écrite AVEC son curseur dans une transaction), `application/` (sync cache-first, filtres,
  flux Drift, `CatalogActions` en ligne, `changedFields`), `presentation/` : `CatalogScreen` à sections
  Produits / Catégories (ADMIN) / Emplacements (ADMIN+MAGASINIER) — une seule destination « Catalogue »,
  l'admin garde 4 onglets ; tableau desktop, lignes mobiles ; `ProductForm` (lecture seule sans
  `product.write`), `CategoryForm`, `LocationForm`.
- `ui/widgets/form_panel.dart` : cadre de formulaire partagé (panneau latéral / plein écran).
- Saisie code-barres = champ texte (douchette USB) ; scan caméra = P1 n°13.
Preuve : `flutter analyze` → No issues found! · `flutter test` → **+159 ~17** All tests passed.
Contre-épreuve : échappement LIKE retiré → test en échec.
Captures (6 nouvelles, 12 à 17) relues par l'agent : 3 défauts corrigés (flèches des listes déroulantes
en carré — icône Lucide ; aide du code-barres tronquée ; code d'emplacement trop petit).
**Audits (2026-09-14)** — `security-reviewer` : **NON CONFORME** (0 critique, 2 importants, 5 mineurs) ;
`reviewer` : **PAS OK, aucun bloquant** (3 à corriger + suggestions). Corrigé, testé, contre-éprouvé :
- I1 (sécu) : UUID en MAJUSCULES dans un corps → une catégorie devenait son propre parent. Décorateur
  `IsCanonicalUuid()` (`common/validation.ts`) sur tous les UUID des DTO catalogue (e2e + contre-épreuve).
- M1 : curseur forgé (id de tirets, date hors plage PostgreSQL) → 500 ; désormais 400 (`isUUID`, date bornée).
- M2 : catégories et emplacements audités (CREATE/UPDATE, avant/après) ; PATCH sans changement → pas d'audit.
- M3 + revue n°2 : verrou pris AVANT toute lecture dans les écritures de catégories (déplacements croisés →
  jamais 3 niveaux) ; verrou d'écriture produits (référence unique sans la casse, `ponytail:` noté).
- revue n°1 (app) : « Toutes les catégories » ne retirait jamais le filtre (Flutter traite `null` comme une
  annulation) → valeur sentinelle + test d'écran.
- revue n°3 : `@MaxLength(20)` sur les seuils ; `barcode` borné à 64.
- suggestions appliquées : garde de version locale (Drift **v4**, colonne `updatedAt` : une page de delta en
  retard n'écrase plus une fiche plus récente) ; recherche locale sans accents.
Preuve : backend `tsc` OK · **60** unitaires · **122** e2e (33 catalogue) ; app analyze propre · **+163 ~17**.

✅ **I2 TRANCHÉ ET FAIT (MEDMEDBEN, 2026-09-14) : coût d'achat visible par ADMIN + MAGASINIER.** Nouvelle
permission `cost.read` (seed : 39 permissions — **relancer `npm run seed`**). `ProductsService.forViewer`
renvoie `lastPurchasePriceHt: null` sans `cost.read` et `mainSupplierId: null` sans `supplier.read` (M4), sur
liste, fiche, code-barres ET delta (e2e sur les 4 chemins × 3 rôles + contre-épreuve). App : ces deux champs
ne sont JAMAIS écrits dans la base locale partagée (test) — un futur écran de marge les lira en ligne.
Preuve : backend **60** unitaires · **123** e2e ; app analyze propre · **+164 ~17**. M5 : ajouter `FreshAccessGuard` sur `POST /products/:id/prices` quand la route sortira du 501.
Notes pour plus tard : refuser un changement d'unité si des mouvements de stock existent (feature Stock) ;
la descente devra transporter `ProductPrice` (feature Ventes).

**Contre-audit `security-reviewer` (2026-09-14) : CONFORME** — I1, I2, M1-M4 fermés. 2 mineurs corrigés : les
réponses de création/modification produit passent aussi par `forViewer` ; `npm run seed` ajouté à chaque
déploiement (`docs/DEPLOYMENT.md`). M5 reste à faire avec la feature Ventes (FreshAccessGuard sur les prix).
**Reprise ICI** : relecture humaine des captures 12-17 par MEDMEDBEN → cocher la dernière case de
`docs/plan.md` (P0 n°2) → **P0 #3 (Stock : quantités, mouvements traçables, projection atomique)**.

### ✅ P0 #3 STOCK — 2026-09-15 · **MEDMEDBEN** (fait, audits corrigés ; relecture humaine en attente)
> MEDMEDBEN a dit « continue » après la P0 #2 : la relecture humaine des captures 12-17 reste NON cochée.
- **Décision MEDMEDBEN** : perte du MAGASINIER = EN ATTENTE jusqu'à validation ADMIN (voir `docs/permissions.md`).
- Migration ADDITIVE `stock_loss_declaration` : table `StockLossDeclaration` + enum `StockLossStatus`.
- `src/stock/stock.service.ts` + `stock.controller.ts` (sorti du module contrat) :
  `GET /stock` (paginé, filtres produit/emplacement, stock hors magasin soumis à `stock.read.warehouse`),
  `GET /stock/movements` (journal paginé, filtres type/période), `GET|POST /stock/losses`,
  `POST /stock/losses/:id/validate|reject` (ADMIN, verrou `FOR UPDATE` : deux validations → une seule perte).
  Toute écriture passe par `StockLedgerService` ; audit CREATE/ADJUST/VALIDATE/CANCEL dans la transaction.
- Handler de sync `MANUAL` réécrit sur `StockService.declareLossInTx` (même règle en ligne / hors-ligne) ;
  `test/sync.e2e-spec.ts` exerce le moteur avec un ADMIN + nouveau test « magasinier hors-ligne = EN ATTENTE ».
- `test/stock.e2e-spec.ts` : 13 tests. Contre-épreuves : règle d'attente retirée → échec ; verrou retiré → échec.
Preuve : `tsc` OK · lint propre · **60** unitaires · **137** e2e.
**App — FAITE** : `features/stock/` — `StockScreen` (destination « Stock », `stock.read.store`) : section Niveaux
(magasin · dépôt · transit · total · disponible par produit, badge « Sous le seuil », fiche : niveaux par
emplacement + 50 derniers mouvements) ; section Pertes (ADMIN/MAGASINIER + `stock.loss`) : liste filtrée,
`LossForm` (UUID client v7, quantité décimale en chaîne), Valider / Refuser (confirmation) pour l'ADMIN.
Stock lu EN LIGNE (jamais un chiffre périmé affiché comme vrai). `activeProductsProvider` ajouté au catalogue.
Coquille mobile : au-delà de 4 destinations, le 4ᵉ onglet devient **« Plus »** (§7).
Preuve : `flutter analyze` propre · `flutter test` **+170 ~20**. Captures 18-20 relues par l'agent (1 défaut
corrigé : liste « Où » sans indication) ; scénarios 08/09/11 passés par « Plus ».
**Audits (2026-09-15)** — `reviewer` : PAS OK (2 bloquants) ; `security-reviewer` : NON CONFORME (1 important,
3 mineurs). Tout corrigé et testé :
- bloquant 1 : perte déclarée seulement au MAGASIN ou au DÉPÔT (vérifié serveur, e2e sur un EMPLACEMENT).
- bloquant 2 : renvoi du même formulaire → même déclaration rendue, jamais une seconde perte (id généré UNE
  fois par `LossForm` ; serveur idempotent pour le même déclarant, 409 pour un autre).
- sécu I1 + revue 3 : `FreshAccessGuard` sur déclarer / valider / refuser ET sur `POST /sync` — un admin
  rétrogradé ne valide plus et ses pertes repassent EN ATTENTE, en ligne comme hors-ligne (e2e + contre-épreuve).
- sécu M1 : dates `from`/`to` strictes, date illisible → 400 (plus de 500).
- sécu M2 : journal — le VENDEUR voit le mouvement PERTE_CASSE sans constat ni déclarant.
- sécu M3 + revue 5 : audit `CREATE` en ligne et hors-ligne, avec l'état appliqué (`auditNewValue` du handler).
- revue 4 : `StockService.visibleLocations` testé (unitaire) ; revue 6 : `docs/plan.md` liste la nouvelle table.
- suggestions : tri whitelisté sur mouvements/pertes ; champ `type` inutile retiré du DTO ; limite de la liste
  des pertes notée `ponytail:`. Motif de refus non saisi dans l'app (le serveur l'accepte) — plus tard.
Preuve : backend `tsc` OK · **62** unitaires · **141** e2e ; app analyze propre · **+170 ~20**.
> ⚠️ Docker s'est arrêté pendant la session : relancé, volume `infra_postgres_dev_data` intact.
**Reprise ICI** : relecture humaine des captures 12-20 par MEDMEDBEN (non faite) → cocher `docs/plan.md` →
P0 #4 (Ventes : tarifs, TVA/ticket/facture, caisse, dettes clients). Rappel : réservation de stock à trancher.

### 🧩 Retours MEDMEDBEN sur la fiche produit (2026-09-15) — en cours
Demandé : fournisseur sur la fiche, photo du produit, quantité à la saisie, état du stock (en stock / peu / fini).
- **Fournisseur** : DÉJÀ PRÉVU — feature **P0 #5**. `Product.mainSupplierId` existe côté serveur ; à la P0 #5,
  ajouter le choix du fournisseur dans `ProductForm` (liste des fournisseurs, masquée sans `supplier.read`).
- ✅ **Quantité à la saisie** : `CreateProductDto.initialStock` (magasin et/ou dépôt, 2 max) → un mouvement
  `AJUSTEMENT_INVENTAIRE` par lieu (operationType PRODUCT) via `StockLedgerService`, dans la transaction de la
  création, tracé dans l'audit. Refus : lieu ≠ MAGASIN/DEPOT, négatif, lieu répété (atomique : rien créé).
  App : champs « Stock au magasin / au dépôt » à la création seulement.
- ✅ **État du stock** : `stock/presentation/stock_status.dart` — Rupture (≤ 0), Stock faible (≤ seuil
  minimum), En stock — colonne « Stock » du catalogue (desktop + mobile), fiche produit, écran Stock.
  Lu en ligne ; sans droit ou hors ligne, rien n'est affirmé.
- ✅ **Photo du produit** : `src/storage/` (MinIO, bucket PRIVÉ, config validée au démarrage : `MINIO_*` dans
  `backend/.env`) ; `POST|DELETE /products/:id/image` (ADMIN + product.write, 2 Mo, type vérifié sur les OCTETS —
  JPEG/PNG/WebP), `GET /products/:id/image` (3 rôles, authentifié, `nosniff`), clé versionnée `imageKey`, audit,
  aucun objet orphelin. App : `image_picker` + `image` (JPEG ≤ 1024 px avant envoi), section Photo du formulaire,
  vignette à la demande (`productImageProvider`, jamais préchargée) dans la liste mobile.
  ⚠️ Image MinIO passée sur `quay.io/minio/minio` (Docker Hub refuse désormais `minio/minio`).
  Preuve : backend **65** unitaires · **147** e2e (photo ×4 sur le vrai MinIO) ; app analyze propre · **+173 ~20**
  (dont un vrai bug trouvé : fichier corrompu → plantage du décodeur, désormais refusé).
**Reprise ICI** : relecture humaine des captures (12-20 + fiche produit avec photo/stock initial) → P0 #4 Ventes.
Preuve : backend **62** unitaires · **143** e2e (stock initial ×2) ; app analyze propre · **+171 ~20**.

### 🚧 P0 #4 VENTES — EN COURS (2026-09-15 · **MEDMEDBEN**)
**Décisions MEDMEDBEN (2026-09-15)** :
- **Pas de réservation de stock en P0** : vente validée = sortie de stock immédiate (`reservedQuantity` reste
  à 0 ; réservation plus tard pour commandes client / devis).
- **N° de facture** : `FA-AAAA-NNNNNN` (ex. `FA-2026-000001`), compteur remis à 1 chaque 1er janvier,
  attribué serveur en transaction (`InvoiceCounter` FACTURE × année).
- **Paiement : ESPÈCES uniquement** (+ vente à crédit dans le plafond du client). Chèque/virement/carte : non.
Découpage (chaque tranche testée + poussée) :
1. ✅ **Prix par tarif** — `POST /products/:id/prices` (ADMIN + price.manage + `FreshAccessGuard`, borne 2 Md
   centimes, audit `ProductPrice` avant/après), `prices` dans chaque produit et dans le delta (produit « touché »).
   App : prix par tarif dans le formulaire (ADMIN), lecture seule pour les autres. Preuve : backend 41 e2e
   catalogue ; app **+175 ~20**.
2. ✅ **Caisse (backend)** — `src/sales/cash-sessions.*` : ouvrir au MAGASIN (1 caisse ouverte par compte, verrou),
   `GET /cash-sessions/current` (corps vide si aucune), clôture = rapport Z (attendu = fond + ventes espèces +
   entrées − sorties ; écart), rapport : le vendeur sa session, l'admin toutes (404 pour autrui). 4 e2e.
3. ✅ **Vente (backend)** — `src/sales/sales.service.ts` : `POST /sales` au MAGASIN, prix NON envoyé par le client
   (tarif du client ou défaut, figé), TVA figée, arrondi au centime demi-haut, remise ADMIN seule, espèces →
   caisse ouverte du vendeur (`CashMovement VENTE_ESPECES`), reste = crédit (client + `sale.credit` + plafond sous
   verrou client), ticket `TK-AAAA-NNNNNN` (séquence `sale_ticket_seq`, migration additive), mouvements VENTE via
   le journal, UNE transaction, idempotent sur l'id client. `GET /sales` (vendeur : les siennes), `GET /sales/:id`.
   Annulation ADMIN : retours stock (RETOUR_CLIENT), sortie de caisse, ANNULEE, audit ; refus si facturée, réglée
   ou caisse clôturée. Ventes normales NON auditées (spec §24).
4. ✅ **Facture (numéro)** — `POST /sales/:id/invoice` : `FA-AAAA-NNNNNN` via `InvoiceCounter` (UPDATE … RETURNING
   sous verrou de ligne, année Africa/Algiers), idempotent, audit VALIDATE. ⏳ **PDF** : moteur unique à choisir.
   Preuve : 19 e2e ventes (stock insuffisant atomique, dernière unité en concurrence, crédit concurrent — contre-
   épreuve verrou retiré → échec —, 5 facturations simultanées consécutives…). Backend **65** unit · **171** e2e.
5. ✅ **Clients + règlements (backend)** — `src/customers/` : liste (recherche nom/téléphone/code) et fiche avec
   dette recalculée, création/modif par ADMIN+VENDEUR, **tarif et plafond : ADMIN seul** (403 sinon, audité) ;
   `POST /payments/customer` : espèces dans la caisse OUVERTE (`CashMovement ENTREE`), jamais au-delà de la dette
   ni du reste dû de la vente visée, verrou client, audit. Fournisseurs et paiement fournisseur restent 501 (P0 #5).
   4 e2e. Backend **65** unit · **175** e2e.
6. ✅ **App** — `features/sales/` : destination « Vente » (ADMIN/VENDEUR + sale.create) ; barre de caisse (ouvrir avec
   fond, clôturer → rapport Z) ; panier (douchette = saisie + Entrée, recherche, +/−, retirer) avec UUID de vente
   stable (renvoi idempotent) ; client facultatif (recherche, dette, plafond) ; estimation HT/TVA/TTC avec les
   MÊMES règles et arrondi que le serveur (testé sur la référence e2e) ; encaissement : espèces reçues → gardé ≤
   total, reste = crédit, monnaie à rendre ; ticket + « Émettre la facture » ; section Clients (création, dette,
   règlement espèces). Le client n'envoie jamais de prix. Preuve : app **+178 ~20**.
7. ✅ **Audits P0 #4** — `security-reviewer` (commit 12b890a : caisse verrouillée `FOR UPDATE` pendant encaissement/
   annulation/règlement, règlement idempotent, droits relus en base, total borné, verrous triés, tarif inactif) puis
   `reviewer` : `expectedTotalTtc` (409 si le total serveur ≠ total affiché — l'app recharge le catalogue), renvoi
   du même id avec un autre panier → 409, annulation refusée si elle rendrait la dette négative (acompte général),
   rapport Z avec entrées/sorties, spec §ventes alignée (FA-AAAA-NNNNNN, ventes non auditées), 5 e2e ajoutés
   (caisse clôturée, règlement rattaché, acompte général, total changé, panier modifié).
   Preuve : backend **65** unit · **183** e2e (`--runInBand`) ; app analyze propre, **+178 ~20**.
8. ✅ **PDF** — moteur UNIQUE `pdfkit` (`backend/src/common/pdf/pdf.ts` : `renderPdf`, `formatDA`, heure d'Alger ;
   polices standard, rien à embarquer dans Docker). `GET /sales/:id/pdf` : **facture A4** si numéro légal (vendeur,
   NIF/RC/NIS/AI, client, lignes PU HT/TVA/total HT, TVA ventilée par taux, TTC, payé/reste, « VENTE ANNULÉE »), sinon
   **ticket 80 mm** ; mêmes droits que le détail (vendeur : ses ventes, 404 sinon). Identité du magasin : variables
   `STORE_NAME/ADDRESS/PHONE/NIF/RC/NIS/AI` (backend/.env.example, infra/.env.example — **à renseigner avant la mise
   en service**). App : bouton « Imprimer le ticket / la facture » (paquet `printing` : impression, « Enregistrer en
   PDF », partage mobile) ; total HT estimé affiché sur chaque ligne du panier. Rendus relus (ticket + facture annulée).
   Captures **21** vente desktop, **22** vente mobile, **23** clients mobile. Preuve : backend **68** unit · **184** e2e ;
   app analyze propre, **+178 ~23**.
   Non fait (volontairement) : archivage des factures dans MinIO (spec : « peuvent », à la demande), montant en
   lettres sur la facture (à confirmer si exigé).
9. ✅ **Contre-audits** — `security-reviewer` **CONFORME** (4 mineurs) · `reviewer` **PAS OK** (1 bloquant) → tout corrigé :
   - **Facture datée du jour de FACTURATION** : colonne `Sale.invoicedAt` (migration ADDITIVE
     `20260915200731_sale_invoiced_at`, anciennes factures remplies avec `soldAt`), imprimée comme date ; le ticket
     d'origine et sa date restent mentionnés. Sinon un ticket du 31/12 facturé le 02/01 portait `FA-2027-…` daté 2026.
   - Annulation : **verrou client** avant le calcul de dette (acompte simultané ne peut plus rendre la dette négative).
   - Renvoi du même id : panier comparé en multi-ensemble (doublons, remises, client) ; code dédié
     `SALE_ALREADY_RECORDED` avec n° et montant de la vente existante → l'app **vide le panier (nouvel id)** au lieu
     de renvoyer en boucle ; `SALE_TOTAL_CHANGED` (montant en DA, plus en centimes).
   - PDF : **facture refusée (422 `STORE_IDENTITY_MISSING`) sans `STORE_NIF` et `STORE_RC`** (le ticket reste
     imprimable) ; hauteur du rouleau selon la longueur des désignations (test unitaire : 200 lignes × 150 car. = 1 page,
     contre-éprouvé) ; PU TTC en Decimal ; PDF bridé à 30/min ; erreur d'impression locale affichée.
   - Docs : exemple `FAC-` retiré de la spec, CONVENTIONS sans « templates HTML ».
   Preuve : backend **72** unit · **184** e2e (`--runInBand`) ; app analyze propre, **+179 ~23** (test « vente déjà
   enregistrée » contre-éprouvé).
   ⚠️ Piège : `npm run lint` fait `--fix` et reformate ~40 fichiers anciens (fins de ligne / prettier) — ne pas les
   committer avec une feature. Les stubs 501 (`_dto` inutilisés) font toujours échouer `lint` : disparaîtront avec leurs features.
10. ⏳ Relecture humaine (captures 21-23, PDF ticket/facture) → **P0 #5 Fournisseurs** (+ fournisseur dans la fiche
   produit, demandé par MEDMEDBEN). À confirmer par MEDMEDBEN : montant en lettres et NIF client sur la facture, mention
   « DUPLICATA » à la réimpression, police arabe (Helvetica n'affiche pas l'arabe).
Hors-ligne des ventes : feature P0 #12 (prérequis N6b).

### 🚧 P0 #5 FOURNISSEURS — EN COURS (2026-09-16 · **MEDMEDBEN**)
**Décisions MEDMEDBEN (2026-09-16)** :
- **Dette fournisseur = reprise de l'existant** : l'admin saisit `Supplier.openingBalance` (ce qui était déjà dû
  avant le logiciel) ; dette = reprise − paiements, les achats (P0 #6) s'y ajouteront. Pas de facture fournisseur
  ligne à ligne en P0 #5 (ce serait la feature Achats faite deux fois).
- **Paiement fournisseur : au choix** — `fromCash: true` → SORTIE de la caisse OUVERTE (rapport Z) ;
  `fromCash: false` → hors caisse (virement, espèces hors tiroir), la caisse n'est pas touchée.
1. ✅ **Backend** — migrations ADDITIVES `supplier_opening_balance` et `supplier_payment_cash_session`
   (`SupplierPayment.cashSessionId` : d'où l'argent est sorti). `src/suppliers/` : liste paginée + recherche
   (nom/téléphone/code, inactifs masqués), fiche, création/modif ADMIN (`FreshAccessGuard`, auditées),
   `POST /payments/supplier` (jamais au-delà du reste dû, verrou fournisseur, idempotent sur l'id, audit).
   La reprise ne peut pas descendre sous ce qui est déjà payé. **Vendeur : aucun accès** (rôle). Stubs 501
   fournisseurs supprimés (`parties.controller.ts`, `SupplierPaymentsController` des ventes) ; `booleanQuery`
   factorisé dans `common/validation.ts`. Preuve : **72** unit · **195** e2e (11 fournisseurs).
2. ✅ **App** — `features/suppliers/` : destination « Fournisseurs » (ADMIN|MAGASINIER + `supplier.read`),
   recherche, dette par fiche, formulaire (reprise de dette, admin), paiement avec bascule « payé depuis la
   caisse » et id stable (renvoi sans double paiement) ; **fournisseur principal dans la fiche produit**
   (demandé par MEDMEDBEN) affiché seulement avec `supplier.read`. Captures **24** (desktop) et **25**
   (paiement mobile). Preuve : analyze propre, **+184 ~25**.
3. ✅ **Audits P0 #5** — `security-reviewer` **CONFORME** (4 mineurs) · `reviewer` **PAS OK** (1 bloquant) → corrigés :
   - **Bloquant : la caisse pouvait passer en négatif.** Un paiement en espèces est désormais borné par ce que le
     tiroir contient (`CASH_INSUFFICIENT`) — contre-éprouvé : garde retirée → le test échoue.
   - Renvoi d'un paiement avec un AUTRE montant → 409 `PAYMENT_ALREADY_RECORDED` (fournisseurs ET règlements clients).
   - Audit : `email` et `notes` tracés (fournisseurs et clients) — une modification d'email ne passait pas au journal.
   - Liste fournisseurs : un seul `groupBy` au lieu d'un agrégat par ligne (N+1) ; champs texte trimés ;
     `supplierSearchProvider` lié au compte connecté ; droits d'écriture de l'app alignés sur le guard (rôle + permission).
   - Checklist P0 #5 ajoutée à `docs/plan.md`.
   Reste noté pour P0 #6 (Achats) : correction/annulation d'un paiement fournisseur (règle 7), historique des
   paiements consultable, tri `?sort=` figé sur les listes clients/fournisseurs.
   Preuve : backend **72** unit · **197** e2e ; app analyze propre, **+184 ~25**.
4. ⏳ Relecture humaine (captures 24-25).

### 🚧 P0 #6 ACHATS — CODE LIVRÉ, RELECTURE HUMAINE EN ATTENTE (2026-09-16 · **MEDMEDBEN**)
**Décisions MEDMEDBEN (2026-09-16)** :
- **La dette fournisseur augmente à la RÉCEPTION** (quantités réellement reçues), pas à la commande.
  Conséquence pour P0 #7 : `SuppliersService.debt` devra ajouter Σ(lignes reçues × prix) à `openingBalance`.
- **Surlivraison REFUSÉE** : on ne réceptionne jamais plus que le reste à recevoir d'une ligne de commande
  (le magasinier fait d'abord modifier la commande).
1. ✅ **Backend commandes** — `src/purchases/purchase-orders.{service,controller}.ts`, `dto/purchase-order.dto.ts`,
   `purchases.module.ts` (déclaré dans `app.module.ts`, stub 501 des commandes retiré du contrat ; les réceptions
   restent en 501). Numéro `BC-AAAA-NNNNN` par `common/document-number.ts` (**générateur unique**, `sales.service.ts`
   l'utilise désormais aussi pour `FA-`). Création ADMIN+MAGASINIER (BROUILLON, idempotente sur l'id, fournisseur et
   produits actifs exigés, quantité > 0, prix et TVA figés, totaux bornés), `PATCH` tant que BROUILLON/COMMANDEE
   (lignes remplacées), `confirm` ADMIN (idempotent, verrou de ligne), `cancel` ADMIN (refus si réception existe),
   liste filtrée (statut, fournisseur) + détail avec reste à recevoir. Tout audité.
   Preuve : **9 e2e** `test/purchase-orders.e2e-spec.ts`. L'exemple « 501 » de `auth.e2e-spec.ts` vise désormais
   `/api/receptions` (commandes implémentées).
2. ✅ **App** — `features/purchases/` : destination « Achats » (ADMIN|MAGASINIER + `purchase.create`), liste avec
   statut, formulaire (fournisseur, lignes produit/quantité/prix d'achat HT, total estimé, id stable), actions
   « marquer envoyée », « confirmer » et « annuler » (ADMIN seul, confirmation demandée), consultation des lignes
   (reçu / reste) une fois confirmée. Captures **26** (liste) et **27** (nouvelle commande). 5 tests widget.
   Preuve (2026-09-16) : backend **72** unit · **206** e2e (`--runInBand`) ; app analyze propre, **+189 ~27**.
   ⚠️ Piège machine : Docker Desktop était arrêté → e2e tous en échec (`AggregateError`). Le relancer d'abord.
3. ✅ **Audits P0 #6** — `security-reviewer` **NON CONFORME** (2 importants, 3 mineurs) · `reviewer` **PAS OK**
   (5 points) → corrigés :
   - **L'admin ne confirme que la version qu'il a vue** : `POST /purchase-orders/:id/confirm` exige
     `expectedUpdatedAt` ; commande modifiée entre-temps → 409 (contre-éprouvé). L'app envoie l'`updatedAt` affiché.
   - **Audit de modification complet** : lignes (produit, quantité, prix, TVA), dates et note avant/après — un échange
     de prix à total égal reste visible.
   - Dates strictes : `common/api-date.ts` (`parseApiDate`, utilisé aussi par le journal de stock) — `2026-W05` ou
     `2026-02-30` → 400, plus jamais 500 ni date fausse.
   - Transition unique BROUILLON → COMMANDEE (retour en brouillon refusé) ; modification refusée dès qu'une
     réception existe (les lignes ne sont jamais effacées sous une réception) ; renvoi du même id avec un autre
     contenu → 409 ; note trimée en modification ; « Annuler » n'est plus proposé sur une commande en cours de réception.
   - Tests ajoutés : version périmée, audit des prix, transitions refusées, réception existante, renvoi modifié,
     dates, arrondi demi-haut par ligne.
   Preuve : backend **79** unit · **212** e2e (`--runInBand`) ; app analyze propre, **+189 ~27**.
   Dette notée : `MAX_MONEY` à déplacer dans `common/` ; liste des commandes limitée à 200 sans pagination.
4. ⏳ Relecture humaine (captures 26-27) → **P0 #7 Réceptions** (stock +, `lastPurchasePriceHt`, dette fournisseur =
   reprise + Σ reçu × prix − paiements, statuts PARTIELLEMENT_RECUE/RECUE, surlivraison refusée).
   **Obligatoire en P0 #7** (audit sécu) : la création d'une réception prend le MÊME `SELECT … FOR UPDATE` sur
   `PurchaseOrder` que `cancel`/`update`, refuse ANNULEE (et réceptionne seulement une commande CONFIRMEE ou
   PARTIELLEMENT_RECUE), avec un test e2e annulation ↔ réception simultanées.

### ▶️ ENSUITE
Feature **P0 #2** — plan détaillé ci-dessous, contrat backend figé (routes 501).

### 📋 Plan de la P0 #2 — Produits + catégories + emplacements + codes-barres (préparé, non commencé)
Contrat existant (routes 501) : `products.controller.ts`, `locations.controller.ts`. Ajustements prévus :
1. **Backend**
   - Migration additive : séquence PostgreSQL `product_internal_barcode_seq`.
   - `common/barcode/` : code interne **EAN-13 préfixe `20`** (préfixe « usage interne » GS1, jamais
     porté par un produit fabricant) + 10 chiffres de séquence + clé ; contrôle de clé des GTIN
     saisis (8/12/13 chiffres) ; retry sur collision (contrainte unique) — règle 15.
   - Produits : liste paginée `{data, meta}` (le contrat renvoie un tableau nu → corrigé), recherche
     nom/SKU/code-barres/marque, filtres catégorie + inactifs, tri whitelisté ; création (ADMIN,
     `product.write`, id client accepté) ; PATCH (sku/barcode corrigeables, `isActive` exige
     `product.disable`) ; audit create/update ; `setPrice` reste 501 (feature Ventes/tarifs).
   - Catégories : liste plate (le client fait l'arbre), création, **PATCH à ajouter** ; 2 niveaux
     (catégorie → sous-catégorie), nom unique par parent (sans casse).
   - Emplacements : seuls les `EMPLACEMENT` se créent (MAGASIN/DEPOT/TRANSIT = uniques, seed) ;
     code dérivé `A-02-04-03` si absent ; **PATCH à ajouter** (renommer, désactiver).
   - Référentiels en lecture : `GET /pricing/tax-rates`, `GET /pricing/tiers` (le formulaire produit
     choisit la TVA).
   - **Descente delta du catalogue** (`docs/context.md` : catalogue complet en local, delta only) :
     `GET /api/catalog/changes?cursor=` → produits/catégories/emplacements/TVA modifiés depuis un
     curseur opaque `(updatedAt, id)` par type (robuste aux mises à jour de masse au même instant),
     inactifs compris, pages bornées + `hasMore`.
2. **App** : `features/catalog/` (data/application/presentation{desktop,mobile}) ; Drift v3 (tables
   catalogue + curseur) ; lecture **cache-first** ; écrans Produits (tableau desktop SKU mono /
   liste mobile), fiche produit (lecture pour tous, édition ADMIN), Catégories (ADMIN),
   Emplacements (ADMIN + MAGASINIER) ; onglet mobile « Plus » au-delà de 4 destinations (§7).
   Saisie code-barres : champ texte (douchette USB = clavier) — le scan caméra est la P1 n°13.
3. **Tests** : unitaires (EAN-13, curseur), e2e (CRUD, matrice des 3 rôles, génération unique +
   collision, règles catégories/emplacements, delta), app (dépôt local, écrans, formulaires).

## Relais précédent (MEDMEDBEN, 2026-09-10) — conservé pour l'historique
- Date : 2026-09-10 · Qui : **MEDMEDBEN** · Session interrompue (budget de tokens)

### ✅ FAIT ET PROUVÉ

**B. Dette AuditLog — SOLDÉE.**
`backend/src/users/users.service.ts` réécrit : chaque mutation sensible (création, changement de
rôle/permissions, activation/désactivation, reset de mot de passe, révocation) s'exécute dans un
`prisma.$transaction` et écrit son `AuditLog` DANS la même transaction (règles 3 et 7).
- Acteur pris via `@CurrentUser()` + IP via `@Ip()` → `ActorContext` (`users.controller.ts`).
- `auditSnapshot()` ne sérialise JAMAIS `passwordHash` ni un mot de passe : le journal est
  lisible par l'admin, il ne doit pas devenir une fuite. Un reset ne trace que le FAIT du reset.
- `revokeAllInTx()` duplique volontairement `AuthService.revokeAllForUser` : ce dernier utilise sa
  propre connexion et casserait l'atomicité.

**A. Écrans (design AMPÈRE appliqué) — faits :**
- `ui/theme/ampere_colors.dart` : `ThemeExtension` avec les **4 palettes** (§2.1-§2.4) — desktop et
  mobile n'ont pas les mêmes valeurs, la palette suit la LARGEUR d'écran (`main.dart` builder).
- `ui/theme/ampere_typography.dart` : échelles §3.1/§3.2 + géométrie §4 (rayons, cibles tactiles).
- `ui/theme/app_theme.dart` : `AppTheme.mobile(dark:)` / `AppTheme.desktop(dark:)`.
- `ui/theme/theme_controller.dart` : thème **persisté** en `LocalSettings` (Drift), sombre par défaut.
- Police **Archivo** variable bundlée : `app/fonts/Archivo-Variable.ttf` (+ `OFL.txt`), déclarée
  dans `pubspec.yaml`. Icônes **Lucide** (`lucide_icons_flutter`).
- `ui/widgets/screen_state.dart` refait : 7 états (dont `noResults`), **squelettes** au chargement
  (§8 interdit la roue centrée), `SyncIndicator`, `AmpereBadge`, `AmpereIconChip`,
  `AmpereFieldLabel`, `AmpereInlineAlert`.
- Écrans : `login_screen.dart` (refait), `change_password_screen.dart` (refait — gère **forcé ET
  volontaire** via `forced:`), `profile_screen.dart` (**nouveau** : identité, rôles, changement de
  mot de passe, « déconnecter tous mes appareils », bascule de thème, déconnexion).
- Gestion utilisateurs ADMIN (**nouveau**) : `features/users/` — `users_controller.dart`,
  `users_screen.dart` (liste, recherche, badges, menu d'actions : modifier / activer-désactiver /
  reset mot de passe / révoquer sessions), `user_form_sheet.dart` (création + édition + choix du
  rôle parmi les 3 figés).
- Data : `data/api/users_api.dart`, `data/models/user_models.dart`, provider `usersApiProvider`.
- Shells recâblés : `desktop_shell.dart` (sidebar 246 px, barre 56 px, bascule thème),
  `mobile_shell.dart` (onglets par rôle, badge sync permanent). L'entrée « Utilisateurs »
  n'apparaît que pour l'ADMIN.

### Preuves réelles (sorties collées)
```
$ cd backend && npm test
Test Suites: 4 passed, 4 total · Tests: 33 passed, 33 total

$ npm run test:e2e
PASS test/users-audit.e2e-spec.ts   <-- NOUVEAU (9 tests)
PASS test/sync.e2e-spec.ts
PASS test/auth.e2e-spec.ts
Test Suites: 3 passed, 3 total · Tests: 43 passed, 43 total

  Audit de la gestion des comptes (e2e)
    √ la création d'un compte est tracée, avec son auteur
    √ la trace ne contient JAMAIS de mot de passe
    √ un changement de RÔLE est tracé avec l'avant et l'après
    √ une désactivation est tracée
    √ une réinitialisation de mot de passe est tracée sans le secret
    √ une révocation de sessions est tracée avec leur nombre
    √ une mutation REFUSÉE n'écrit AUCUNE trace (atomicité)
    √ désactiver le DERNIER admin actif est refusé, et ne trace rien
    √ l'audit reste réservé à l'ADMIN

$ cd app && flutter analyze
No issues found!          (0 error, 0 warning, 0 info)

$ flutter test
00:05 +86: All tests passed!     (86 tests, dont 8 nouveaux sur users_screen)
```

### ⛔ CE QU'IL RESTE À FAIRE (reprise ICI)

1. **`flutter build windows --release` : NON EXÉCUTÉ cette session** (interrompu volontairement).
   Le mode développeur Windows est désormais actif, mais le blocage précédent était le composant
   **ATL de Visual Studio** (`fatal error C1083: 'atlstr.h'`), exigé par
   `flutter_secure_storage_windows`. Prérequis : libérer de l'espace sur `C:` (il restait ~1,0 Go)
   puis ajouter `Microsoft.VisualStudio.Component.VC.ATL` via Visual Studio Installer.
   **Le noter ici sans le contourner** si ça ne passe toujours pas.
2. **Audit `security-reviewer`** sur cette feature : **PAS ENCORE LANCÉ** (obligatoire avant de
   marquer la feature terminée — `CLAUDE.md` § Méthodologie 5).
3. **Revue `reviewer`** : pas encore lancée.
4. Cocher la checklist de la feature dans `docs/plan.md`.
5. Vérification manuelle humaine (capture d'écran) — critère « tâche terminée ».

### 🎨 DESIGN SYSTEM — NOUVEAU DOCUMENT, À LIRE AVANT TOUT ÉCRAN

**`docs/design-system.md` (AMPÈRE)** a été ajouté et **fait foi pour l'APPARENCE**.
Portée : couleurs, typographie (**Archivo**), espacements, rayons, icônes (**Lucide**), aspect des
composants et des états, thème **sombre par défaut** + clair.
**Il ne change AUCUNE logique** : rôles (3, figés), schéma, permissions, numérotation, workflows
restent régis par `CLAUDE.md` / `spec-fonctionnelle.md` / `permissions.md` / `context.md`.
**En cas de contradiction, la logique du projet gagne.**

Déjà implémenté et à RÉUTILISER — ne pas réinventer un thème :
| Besoin | Où |
|---|---|
| Jetons de couleur (4 palettes §2.1-§2.4) | `app/lib/ui/theme/ampere_colors.dart` → `AmpereColors.of(context)` |
| Typographie §3 + géométrie §4 | `app/lib/ui/theme/ampere_typography.dart` (`AmpereType`, `AmpereGeometry`) |
| ThemeData | `app/lib/ui/theme/app_theme.dart` → `AppTheme.mobile(dark:)` / `AppTheme.desktop(dark:)` |
| Thème persisté | `app/lib/ui/theme/theme_controller.dart` (`themeModeProvider`) |
| États d'écran, badges, pastilles, alertes | `app/lib/ui/widgets/screen_state.dart` |

⚠️ La palette suit la **largeur d'écran** (desktop ≠ mobile), choisie dans le `builder` de
`main.dart`. Un widget ne lit JAMAIS le thème : il lit `AmpereColors.of(context)`.

### ▶️ OÙ REPRENDRE EXACTEMENT

Tout le code ci-dessus est **committé, compile, analyse propre, tests verts**. Il ne reste
QUE les points 1 à 5 de la liste précédente pour clore la feature P0 #1. **Aucun code métier
n'est à réécrire.** Ensuite → feature P0 #2 (Produits + catégories + emplacements + codes-barres),
dont le contrat backend est déjà figé (routes 501 dans `api-contract.module.ts`).

## Sessions précédentes (à conserver — savoir durable)

### Étape 3 — socle de sync (2026-09-09, Ratybox)
- `POST /api/sync` idempotent : `CONFIRMEE` / `REJETEE` mémorisés, `NON_TRAITEE` jamais.
- `StockLedgerService` (`src/stock/`) : règle 2 (mouvement source de vérité + projection dans
  la même transaction) + anti-stock-négatif, avec `SELECT … FOR UPDATE` contre les ventes
  concurrentes de la dernière unité. **Tout mouvement de stock doit passer par lui.**
- Étendre le sync = **écrire un handler**, jamais toucher au moteur (voir `CONVENTIONS.md` § Sync).
  Un seul handler existe : `MANUAL` (perte/casse). Les autres types répondent `NON_TRAITEE`.
- Migration additive `20260909065518_sync_rejection_code`.
- Audit passé, 3 correctifs : id d'entité déjà pris ne gèle plus la file · mémoire
  d'idempotence cloisonnée par utilisateur · rôle **ET** permission vérifiés par mutation.

### Étapes 1 et 2 — schéma, OpenAPI, auth, seed (2026-09-09, MEDMEDBEN)
- **Schéma** : 35 tables (`20260909024741_phase0_schema_initial`).
- **Contrat OpenAPI** sur `/docs` ; les routes non implémentées répondent **501
  `NOT_IMPLEMENTED`**, jamais une 404 trompeuse.
- **Auth** : comptes créés par l'admin seul ; login email OU téléphone (argon2id) ; access JWT
  15 min ; refresh **opaque** stocké en SHA-256, 90 j glissants, **rotation à chaque appel**,
  révocable ; `mustChangePassword` verrouille l'API ; guards globaux `JwtAccessGuard` puis
  `RolesGuard`.
- **Seed** idempotent : 38 permissions, 3 rôles, 3 emplacements, 2 tarifs, 2 TVA, 1 admin.

### Pièges d'infrastructure — ne pas les re-découvrir
- **Node ≥ 22.12 obligatoire** (Prisma 7 refuse Node 23.x). Validé sur 22.14 et 22.23.2.
- **`DATABASE_URL` est câblé à DEUX endroits** : `prisma.config.ts` = **CLI**,
  `PrismaService` = **runtime** (Prisma 7 exige un *driver adapter* `PrismaPg`).
- **Client Prisma généré dans `src/generated/`** : ailleurs, il décale la sortie du build.
- **`incremental` retiré de `tsconfig.json`** : avec le `deleteOutDir` de Nest, tsc croyait le
  build à jour alors que `dist/` venait d'être supprimé → build silencieusement vide.
- **`npx prisma migrate dev` ne régénère pas toujours le client** : enchaîner `npx prisma generate`.
- **Flutter est hors PATH** sur cette machine : `export PATH="/c/flutter/bin:$PATH"`.
- ⚠️ **Reste à supprimer à la main** : `backend/generated/` (mort, gitignoré).

### Permissions — règles à ne pas oublier
- `docs/permissions.md` est **VALIDÉE (2026-09-09)**. Traduction technique unique :
  `backend/src/common/permissions.ts`, lu par le seed **et** par les guards.
- Le **vendeur n'a aucun accès aux fournisseurs** — verrouillé par un test e2e.
- ⚠️ Le seed fait autorité sur les permissions des rôles (il utilise `set`). Après toute
  modification de `permissions.ts`, **relancer `npm run seed`**.
- **Garde-fou structurel** : une route authentifiée **sans `@Roles` explicite est refusée**.

## Dette assumée (à traiter à sa feature)
- **`AuditLog` sur la gestion de comptes** → à faire dans la feature P0 n°1, ci-dessus.
- **UX de réconciliation des mutations rejetées** — `docs/context.md` §6 exige que
  l'utilisateur puisse **agir** sur un rejet (annuler / corriger). Aujourd'hui le rejet est
  bien COMPTÉ et affiché dans l'indicateur, mais aucun écran ne liste les mutations rejetées
  avec leur motif, et `MutationQueue.discard()` n'a encore aucun appelant. **Prérequis de la
  première feature qui crée des mutations (Ventes)** — sinon le §6 reste à moitié tenu.
- **Fenêtre de grâce sur le refresh token** (relevée à l'audit, non corrigée) : si la rotation
  aboutit côté serveur mais que la réponse se perd, le client se retrouve avec un refresh
  mort-né et doit se reconnecter. Correctif propre = accepter côté serveur un refresh révoqué
  depuis moins de ~30 s en renvoyant le successeur déjà émis, au lieu de déclencher la
  détection de vol. À faire quand on touchera à l'auth.
- **Réservation de stock** (`Stock.reservedQuantity`) : le disponible la déduit déjà, mais
  **rien ne la remplit**. À trancher au démarrage de la feature Ventes.
- **Débit et taille de corps sur `/sync`** : throttle global 120 req/min **par IP** (tous les
  postes du magasin sortent derrière la même IP) et limite de corps Express de **100 ko** —
  un lot de 200 ventes dépassera. À calibrer quand le premier handler lourd arrivera.
- **Base Drift locale non chiffrée** : conforme au besoin actuel (seuls les tokens exigent le
  stockage sécurisé), à reconsidérer si des appareils mobiles non maîtrisés entrent dans le périmètre.
- **Delta sync descendant** (téléchargement du sous-ensemble par rôle, curseur serveur) :
  n'existe pas encore. À faire avec les features qui ont des données à descendre, avant la
  mise en service réelle.
- **Formatage** : le dépôt n'est pas `prettier`-clean. À passer en une fois, dans un commit
  dédié, quand les deux devs sont d'accord — pas au milieu d'une feature.

## Avancement par feature

| Feature | Statut | Backend | Frontend | Tests | Sécurité |
|---|---|---|---|---|---|
| **Phase 0 — Fondation** | 🟢 **Terminée** | 🟢 Schéma · OpenAPI · Auth · Sync | 🟢 Structure, session, sync, thème | 🟢 67 backend + 73 app | 🟢 3 audits passés |
| **Auth + utilisateurs (P0 #1)** | 🟢 **Close** (build Windows : prérequis ATL machine) | 🟢 Complet, durci (3 tours d'audit) | 🟢 Validé par MEDMEDBEN | 🟢 55 unit + 89 e2e · 147 app | 🟢 CONFORME |
| Produits + catégories + emplacements | 🟡 **~95 %** — relecture humaine des écrans | 🟡 Contrat figé (501) | — | — | — |
| Stock + mouvements | 🟡 **~95 %** — relecture humaine | 🟢 Lecture, journal, pertes + validation | 🟢 Niveaux, pertes, « Plus » mobile | 🟢 141 e2e · 170 app | 🟢 corrigé |
| Ventes (tarifs, TVA/facture, caisse) + dettes clients | 🟡 **Code livré**, relecture humaine en attente | 🟢 Panier, TVA, ticket/facture PDF, caisse, crédit + échéance | 🟢 Vente, caisse, rapport Z, clients | 🟢 e2e + widget | 🟢 CONFORME |
| Fournisseurs + clients + dettes fournisseurs | 🟡 **Code livré**, relecture humaine en attente | 🟢 Fiches, reprise de dette, paiements, contre-passation | 🟢 Fournisseurs, clients, historiques | 🟢 e2e + widget | 🟢 CONFORME |
| Achats | 🟡 **Code livré**, relecture humaine en attente | 🟢 Commandes, statuts, confirmation ADMIN, annulation | 🟢 Liste, formulaire, actions | 🟢 15 e2e · 5 widget | 🟢 corrigé |
| Réceptions (dont partielles) | 🟡 **Code livré**, relecture humaine en attente | 🟢 Partielles, surlivraison refusée, dette | 🟢 Réception depuis la commande | 🟢 11 e2e · 6 widget | 🟢 corrigé (2 importants) |
| Transferts magasin↔dépôt | 🟡 **Code livré**, relecture humaine en attente | 🟢 Demande → acceptation → préparation → expédition → réception, écarts | 🟢 Liste, actions, quantités | 🟢 e2e + widget | 🟢 CONFORME |
| Inventaire + tournant | 🟡 **Code livré**, relecture humaine en attente | 🟢 Comptage, écarts, ajustement ADMIN (delta, jamais absolu) | 🟢 Liste, comptage | 🟢 e2e + widget | 🟢 CONFORME |
| Planning hebdomadaire | 🟡 **Code livré**, relecture humaine en attente | 🟢 Tâches cloisonnées par membre, retard calculé | 🟢 Semaine, formulaire | 🟢 e2e + widget | 🟢 CONFORME |
| Historique/audit | 🟡 **Code livré**, relecture humaine en attente | 🟢 Journal immuable, ADMIN seul, lecture fraîche | 🟢 Écran filtrable | 🟢 e2e + widget | 🟢 CONFORME |
| Handlers de sync par opération P0 | 🟡 **Code livré** (2026-09-22) | 🟢 Vente, caisse, réception, transferts, règlements clients | 🟢 File, reprise, rejets | 🟢 e2e par opération | 🟢 CONFORME |
| Scanner mobile (P1 #13) | 🟠 **Code écrit, PREUVE APPAREIL MANQUANTE** | — | 🟢 Écran caméra + fiche produit | 🟢 10 tests (sans caméra) | 🟢 CONFORME |
| Écrans dépôt hors-ligne (P1 #14) | 🟠 **Code écrit, PREUVE APPAREIL MANQUANTE** | — | 🟢 Listes gardées 72 h, bandeau daté | 🟢 e2e + widget | 🟢 corrigé (2 élevés) |
| Tableau de bord (P1 #15) | 🟡 **Code livré** (2026-09-23) | 🟢 Un bloc par permission, `null` si interdit | 🟢 Accueil desktop + mobile | 🟢 12 e2e · 8 widget | 🟢 corrigé (2 moyens) |
| Notifications (P1 #16) | 🟡 **Code livré** (2026-09-23) | 🟢 Alertes dans la transaction de l'opération | 🟢 Boîte + badge des 2 coquilles | 🟢 11 e2e · 8 widget | 🟢 corrigé (2 moyens) |
| Communication interne (P1 #17) | 🟡 **Code livré** (2026-09-24) | 🟢 Fils, garde sur la PARTICIPATION (404) | 🟢 Liste, fil, formulaire | 🟢 10 e2e · 7 widget | 🟢 corrigé (1 élevé) |
| Signalement de problème (P1 #18) | 🟡 **Code livré** (2026-09-25) | 🟢 États gardés DANS la transaction, photo bornée | 🟢 Liste, fiche, photo, attribution | 🟢 17 e2e · 5 unit · 14 widget | 🟢 corrigé (2 bloquants, 2 moyens) |
| Réapprovisionnement (P1 #19) | 🟡 **Code livré** (2026-09-25) | 🟢 Règle unique partagée, alertes au franchissement | 🟢 Liste triée par urgence, quantité modifiable | 🟢 24 e2e · 9 unit · 13 widget | 🟢 corrigé (2 bloquants) |
| Produits dormants / produits demandés (P1 #20) | 🟡 **Code livré** (2026-09-26) | 🟢 Requêtes bornées, CA réservé à l'admin | 🟢 Écran à deux onglets | 🟢 23 e2e · 14 widget | 🟢 corrigé (1 élevé, 2 bloquants) |
| Rapports ventes/stock/achats (P1 #21) | 🟡 **Tranches A et B livrées et auditées** (2026-09-26) | 🟢 3 lectures, ADMIN seul, jours d'Alger | 🟢 Écran « Activité » | 🟢 26 e2e · 12 widget | 🟢 corrigé (1 bloquant) |
| Exports Excel/CSV + PDF (P1 #21 tranche B) | 🟡 **Code livré et audité** (2026-09-26) | 🟢 3 rapports + 8 listes, garde de la liste, relue en base | 🟢 Un bouton Exporter par écran | 🟢 24 e2e · 23 unit · 5 widget | 🟢 corrigé (1 bloquant, 3 moyens) |
| Devis (P1 #21a) | 🟡 **Code livré et audité** (2026-09-26) | 🟢 Prix partagé avec la vente, conversion atomique et concurrente | 🟢 Panier → devis, écran Devis | 🟢 22 e2e · 7 widget | 🟢 corrigé (2 bloquants, 1 élevé) |
| Étiquettes code-barres (P1 #21b) | 🟡 **Code livré et audité** (2026-09-27) | 🟢 PDF A4 / rouleau, prix du tarif, codes lisibles | 🟢 Bouton du Catalogue | 🟢 9 e2e · 5 unit · 3 widget | 🟢 corrigé (1 moyen, 2 importants) |
| Bons PDF + import (P1 #21c) | ✅ **Livré et audité** (2026-09-27) | 🟢 Bons PDF ; import à blanc puis tout ou rien | 🟢 Imprimer ; Importer (admin) | 🟢 16 e2e · 19 unit · 10 widget | 🟢 audité (2 élevés corrigés) |

Légende : 🔴 non commencé · 🟠 code écrit, preuve manquante · 🟡 code livré et prouvé par les tests, relecture
humaine en attente · 🟢 terminé et validé par MEDMEDBEN

> **Ce tableau était FAUX jusqu'au 2026-09-24** : transferts, inventaire, planning, audit et handlers de sync
> y étaient marqués « non commencé » alors qu'ils sont livrés depuis des jours. Un relais qui s'y fiait aurait
> refait le travail. Le mettre à jour fait partie de la clôture d'une feature, au même titre que les tests.

## Décisions en attente
- ~~Matrice de permissions CRUD~~ → **VALIDÉE le 2026-09-09** (`docs/permissions.md`).
- Confirmer les canaux de notification temps réel (WebSocket) au moment de la feature Notifications (P1).
- **Quand réserve-t-on du stock** (`reservedQuantity`) et quand la réservation expire-t-elle ?
  À trancher au démarrage de la feature Ventes.
- **Permissions « à la carte »** (2026-09-11, bloquant de la contre-revue P0 #1) : liste des
  permissions réellement attribuables par rôle, ou cumul par les rôles seulement ? Voir « Ce qu'il
  reste à faire », point 3. MEDMEDBEN + Ratybox.
- **Séparation des tâches** : `stock.adjust.validate`, `inventory.validate` et `sale.cancel` ne sont
  pas dans `ADMIN_ONLY_PERMISSIONS` — un magasinier pourrait se voir accorder la validation de ses
  propres ajustements. À confirmer (contre-audit sécurité, point 4).
- **`CONVENTIONS.md` réécrit le 2026-09-11** (structure Flutter : `data/` dans la feature,
  `presentation/{desktop,mobile}`, `lib/data` = infrastructure partagée) : à valider par MEDMEDBEN.

## 2026-11-13 — Stock « Rupture » partout après changement de VPS (corrigé)
- Cause 1 : le catalogue local (Drift) n'était jamais purgé. Après le passage sur une nouvelle base, l'app gardait les ANCIENS emplacements (Magasin/Dépôt, anciens ids) et lisait le stock à l'ancien id => 0 => « Rupture ».
  Correctif : le curseur `/products/changes` porte `ds` (id du plus ancien emplacement = identité de la base) ; curseur d'une autre base ou sans `ds` => `reset: true`, l'app efface `catalogEntries` avant d'enregistrer la page (`catalog_repository.dart`). Test : `backend/src/products/catalog-reset.spec.ts`, `app/test/catalog_repository_test.dart`.
- Cause 2 : créer un produit avec stock initial ne relisait pas `stockByProductProvider` (Vente restée ouverte => « Rupture »). `CatalogActions.saveProduct` l'invalide maintenant.
- Preuves : backend tsc OK + spec 3/3 ; app analyze 0 issue, 562 tests OK.

## 2026-11-13 — Étiquettes : UN seul format, 35 × 45 mm portrait
- Décision MEDMEDBEN : plus de planche A4 ni de taille réglable. `backend/src/products/labels.ts` : `LABEL` 35 × 45 mm, nom (2 lignes) + prix en gros centrés en haut, code-barres sur toute la largeur utile (29 mm) et toute la hauteur restante, code en clair dessous. `format` du DTO accepté mais ignoré (anciennes apps).
- App : le dialogue ne demande plus que les exemplaires ; Paramètres n'a plus la taille d'étiquette (colonnes `labelWidthMm/HeightMm` laissées en base, inutilisées). Web : `pdf_print.js` impose déjà `@page size` à la taille du PDF => 35 × 45 forcé.
- Preuves : jest src/products 11/11, tsc + eslint OK, rendu relu (`npx ts-node test/tools/print-samples.ts <dossier>`) ; app analyze 0, 562 tests OK. e2e `test/labels.e2e-spec.ts` mis à jour, NON lancé (Docker requis).

## 2026-11-13 (suite) — Étiquette : contenu dans 30 × 40 mm, impression Windows ajustée au pilote
- Serveur (`labels.ts`) : marge 2,5 mm => tout le contenu dans 30 × 40 mm au centre de l'étiquette 35 × 45 (encre mesurée à 600 dpi : x 2,5–32,5, y 2,7–41,7 mm). Barres sur 30 mm, la marge sert de zone de silence (Code128 court reste ≥ 0,25 mm/barre).
- App (`core/pdf_printing.dart`) : cause du débordement sur 2-3 étiquettes = le plugin `printing` (Windows) envoie un DEVMODE sur mesure « vide » que les pilotes d'étiquettes ignorent, puis imprime à 100 %. Désormais, étiquette sur poste = `usePrinterSettings: true` (papier du pilote) + `fitLabelToPaper` : telle quelle si le pilote a 35 × 45 (±1,5 mm), sinon rastérisée à 406 dpi et ajustée (quart de tour si pilote en paysage). Test : `test/pdf_printing_test.dart`.
- Preuves : jest src/products 11/11, app analyze 0, 563 tests OK. Build Windows bloqué : ATL absent de VS Build Tools 2019 (voir docs/BUILD.md §1.2).

## 2026-11-13 (suite) — Poste : imprimante retenue dès la 1re impression + build Windows
- `core/pdf_printing.dart` : sur poste, sans imprimante enregistrée pour cette sorte de papier, l'app la demande UNE fois (`Printing.pickPrinter`), la retient, puis imprime directement ; ensuite plus aucune boîte. Changer : Mon profil → Imprimantes de ce poste.
- Build : ATL installé ; `flutter build windows --release --dart-define-from-file=config/prod.json` OK → `app/build/windows/x64/runner/Release/gestion_magasin.exe`. App : analyze 0, 563 tests OK.

## 2026-11-13 (suite) — « Rupture » en Vente : stock lu par TYPE de lieu ; quantités au Catalogue
- Cause : Vente (1er MAGASIN du cache), fiche (dernier), page Stock (map) lisaient le stock magasin par un id d'emplacement du CACHE local ; un id périmé => 0 => « Rupture » alors que le total était juste.
- Correctif : `GET /stock` renvoie `locationType` ; app : `ProductStock.ofType(type, [repliIds])` = LE calcul unique (Vente tuiles + alertes, fiche Infos produit, page Stock, Catalogue). Test `app/test/product_stock_test.dart`.
- Catalogue : colonnes Magasin / Dépôt (poste) et « Mag. · Dép. » (mobile) ; « — » pour le dépôt sans `stock.read.warehouse`.

## 2026-11-13 (suite) — Clavier : une convention pour toute l'application
- `app/lib/ui/keyboard/keyboard.dart` (LA référence, `kShortcuts` = liste affichée par F1), posé une fois par `KeyboardRoot` dans `main.dart` :
  - Fenêtres : Entrée = bouton principal (dernier bouton PLEIN ou « danger » actif ; jamais « Annuler »), Échap = annuler. Un champ qui a son `onSubmitted` (recherche, montant) garde Entrée ; texte multiligne : retour à la ligne ; bouton/case focalisé : activation native.
  - Panneaux (`FormPanelFrame`) : Entrée = champ suivant, Ctrl+S / Ctrl+Entrée = enregistrer, Échap = fermer.
  - Pages : Ctrl+F = champ de recherche (loupe / douchette), Ctrl+N ou Inser = bouton « Nouveau… » (Chrome garde Ctrl+N : Inser au navigateur). `PageShortcuts` pour une page qui veut un autre geste.
  - Partout : F1 aide, Ctrl+K assistant, Alt+Origine accueil, Alt+1…9 tuiles de l'accueil (touche affichée sur la tuile).
  - Vente : F2 chercher, F4 acheteur, F6 remise, F7 devis, F9 encaisser, Ctrl+Suppr vider (confirmé), Échap efface la recherche ; touches affichées sur les boutons.
- Tests : `test/keyboard_test.dart` (5), `test/sales_screen_test.dart` (+2 : Ctrl+Suppr→Entrée ; stock par type). 572 tests OK.

## 2026-11-13 (suite) — Installateur Windows (Inno Setup)
- `installer/gestion_magasin.iss` + `installer/build-installer.ps1` : build Flutter (prod.json), télécharge `vc_redist.x64.exe` (lien Microsoft) dans `installer/redist/`, compile → `installer/Output/ShinoLighting-Setup-<version>.exe` (version = pubspec). `redist/` et `Output/` ignorés par git.
- L'installateur : Program Files (admin), runtime Visual C++ 2015-2022 x64 installé en silence s'il manque (clé registre VC\Runtimes\x64 ≥ 14.30), raccourcis menu Démarrer + Bureau (option), désinstallation propre, AppId fixe (mise à jour par-dessus). Compilation vérifiée (Inno Setup 6.7.3). Installation réelle sur un PC vierge : NON testée ici.

## 2026-11-15 — Hors ligne complet, effacement réel, caches propres, inventaire suggéré, historique par utilisateur
- **Hors ligne** : handlers de sync `PRODUCT` (produit + prix, id = clé ; code-barres interne attribué serveur) et `QUOTE` (`QuotesService.createInTx`, numéro DV-… à la sync). App : `CatalogActions.saveProduct` (création) et `QuoteActions.createFromCart` passent par `writeOnlineOrQueue` ; produit visible tout de suite dans le cache (date 2000 : la version serveur le remplace). Vente : `issueInvoice` (case « Facture » à l'encaissement) → `SalesService.invoiceIfRequested` en ligne ET à la sync (règle 11 mise à jour dans CLAUDE.md).
- **Effacement** : `DELETE /products/:id` (ADMIN + product.write + product.disable) — seulement sans historique (mouvement autre que le stock initial, ou FK = 409 « désactivez-le »). App : « Supprimer » efface, sinon propose de désactiver.
- **Caches** : `GET /catalog/ids` ; `CatalogRepository.reconcile()` après chaque synchro efface du cache local tout ce que le serveur n'a plus (sauf produit encore en file). Profil (ADMIN) : « Réinitialiser ce poste » (`data/local/device_reset.dart`) vide toute la base locale puis déconnecte — refusé s'il reste des opérations non envoyées.
- **Inventaire** : `GET /inventories/suggestions` (≥ 3 mouvements sur 7 j, hors stock initial, non comptés depuis 24 h) ; carte « À surveiller aujourd'hui » + « Compter ces N » (comptage tournant pré-coché). Suggestion, jamais obligation.
- **Historique** : filtre « Utilisateur » (`userId`, déjà accepté par `/audit-logs`).
- Preuves : backend tsc + eslint OK, jest 188/188 (hors `import.spec`, lent en suite complète, 4/4 seul) ; app analyze 0, 574 tests. e2e non lancés (Docker).
- Audit sécurité (security-reviewer) : BLOQUANT corrigé — un `Problem` lié au produit (FK SET NULL) bloque désormais l'effacement ; deleteMany restreint au stock initial ; photo orpheline sans 500 ; facture impossible → ticket (jamais vente rejetée) ; `/catalog/ids` sans une clé ne vide pas ce type ; reset du poste compté dans la transaction. RISQUE ACCEPTÉ (I1) : une vente hors ligne d'un produit EFFACÉ entre-temps est rejetée à la sync (comme pour un produit désactivé) — n'effacer que des produits d'essai.

## 2026-11-15 (suite) — Produit, fournisseur, motifs, vendu, rapports, inventaire lisible
- **Ajout de produit accessible** : bouton « Ajouter un produit » dans la barre du haut (poste) et action « Nouveau produit » dans Stock (`quickAddProduct`), pour qui a `product.write`.
- **Fournisseur tapé** (fiche produit) : champ texte avec propositions ; nom inconnu → fournisseur CRÉÉ (nom seul) à l'enregistrement, à compléter dans Fournisseurs ; changeable à tout moment. Hors ligne : nouveau fournisseur refusé (vider le champ).
- **Emplacement au dépôt** : le champ n'apparaît que si des emplacements existent (1 magasin + 1 dépôt).
- **Prix d'achat obligatoire** à la création (si le compte peut le saisir).
- **Motifs FACULTATIFS partout** (DTO serveur + écrans : contre-passation, clôture de reliquat, mouvement de caisse, retours client/fournisseur, ajout de stock) ; perte : liste de motifs proposés (`lossReasons`).
- **Stock** : colonne « Vendu » (net des retours, depuis la création) — `GET /stock/sold`.
- **Rapports** : « Activité » est le 1er onglet (section toujours nommée Rapports) ; chiffres cliquables : Ventes/CA/Marge/Remises → historique des ventes de la période, Stock → Stock, Achats → Achats.
- **Inventaire** : zone retirée ; carte « À compter aujourd'hui » grande et lisible (≥ 2 mouvements / 7 j, non comptés depuis 24 h) en tête de l'Inventaire ET du tableau de bord (rôle stock), bouton « Compter ces N produits » → comptage tournant lancé et saisie ouverte.
- Preuves : backend tsc + eslint OK, jest 188 + import 13 ; app analyze 0, 574 tests.

## 2026-11-16 — Paiement fournisseur à la réception + fiche fournisseur « compte »
- Serveur : `CreateReceptionDto.payment {amount, fromCash, method}` ; `ReceptionsService.createInTx` paie dans la MÊME transaction (règle 3) via `SuppliersService.payInTx` (cœur extrait de `pay()`, comportement de `POST /payments/supplier` inchangé) — ADMIN + supplier.payment.create (403 sinon, en ligne comme en synchro), plafond au reste dû, caisse ouverte d'office si besoin (règle 12), clé = celle de la réception (409 si déjà prise).
- App : section « Paiement au fournisseur » dans la réception (Rien / Tout / montant, « sorti de la caisse », reste en dette en direct) ; fiche fournisseur refaite (`supplier_account_panel.dart`) : dette en grand animée + barre payé/reçu, gros bouton « Versement », tuiles d'actions, derniers paiements, contacts copiables. « Je le paie » → « Versement ».
- Audit sécurité : aucun bloquant ; corrigés : clé déjà prise → 409, montant > reçu refusé à l'écran. Mineurs notés : le rejeu d'une réception ne compare pas le paiement (pas de double paiement possible) ; un paiement refusé rejette toute la réception (règle 3), y compris à la synchro.
- Preuves : backend tsc/eslint, jest 176 (+ imports seul) ; app analyze 0, 576 tests.

## 2026-11-16 (suite) — Prix d'achat : historique, « prix à revoir », panier
- Migration `20261116090000_product_cost_changed` (ADD COLUMN `Product.costChangedAt`, additive) : posé par une réception qui CHANGE le prix d'achat, remis à NULL par `setPriceInTx` (tarif refixé). `ProductDto.priceReviewNeeded`.
- `GET /products/:id/cost-history` (product.read + cost.read) : réceptions (date, fournisseur, n°, prix HT, quantité).
- App : fenêtre « Historique des prix » (onglets Achat / Vente, `catalog/presentation/price_history.dart`) — actions de ligne du catalogue, fiche produit, Infos produit (Vente) ; badge « Prix à revoir » (catalogue, panier, Infos produit) ; ligne du panier « Vente X · Achat Y » en couleurs (achat rouge si vente à perte). Curseur catalogue `v3` (re-téléchargement une fois).
- Case « Facture (au lieu d'un ticket) » RETIRÉE de l'encaissement (demande MEDMEDBEN) ; le serveur garde `issueInvoice` (inutilisé par l'app).
- Preuves : backend tsc/eslint ; app analyze 0, 576 tests. Migration à appliquer au déploiement (`prisma migrate deploy`, fait par le conteneur au démarrage).

## 2026-11-18 — Facture directe à chaque vente
- Décision MEDMEDBEN : après une vente il n'y a QUE la facture. `SalesService.createInTx` se termine par `autoInvoice` (numéro FA-… sous transaction, règle 11) : route en ligne, synchro hors ligne, devis converti, confrères. Sans mentions légales / sans `invoice.issue` → reste un ticket (bouton « Émettre la facture » conservé pour ce cas). `CreateSaleDto.issueInvoice` ignoré (compat).
- App : vocabulaire « ticket » retiré de la vente (« Nouvelle vente », « Vente · n article(s) », file : « facture émise à la synchronisation ») ; « Imprimer la facture » quand la vente est facturée.
- CLAUDE.md règle 11 mise à jour. Preuves : backend tsc/eslint, jest 176 ; app analyze 0, 576 tests. e2e `sales*.e2e-spec.ts` NON relancés (Docker) — à vérifier : avec les mentions légales configurées, une vente sort désormais facturée.

## 2026-11-19 — Achat direct, paiement hors caisse, bon de vente, saisies positives
- **Achat direct** `POST /purchases/direct` (+ synchro `PURCHASE_ORDER`, `receptions/direct-purchase.ts`) : panier → une réception par lieu (magasin / dépôt), « en total » posé au dépôt avec `Product.splitPending` (migration `20261119090000`), paiement (total / partiel / rien) sur la dernière réception — tout en UNE transaction. App : `purchases/application/purchase_cart.dart` (brouillon de session) + `presentation/direct_purchase_screen.dart` (fournisseur cherché ou créé sur place, produits du fournisseur ou tous, nouveau produit sur place, destinations Magasin / Dépôt / Les deux / En total, Payé en totalité / En partie / Pas payé). Tuile « Nouvel achat » en tête des Achats ; « Commande à venir » garde l'ancien circuit.
- **Fiche produit** : fournisseur * et prix d'achat * dans les premiers champs ; stock de départ = un ACHAT chez ce fournisseur (Réglé / En partie / Pas encore) ; bouton « Ajouter au panier d'achat » (crée le produit et le pose dans le brouillon).
- **Paiement fournisseur indépendant de la caisse** (`payInTx` : aucune session, aucun retrait) ; dialogue « Versement » sans choix caisse ; réception sans case caisse.
- **Vente** : PDF « BON DE VENTE » (jamais « ticket ») ; bouton « Émettre la facture » retiré (facture directe) ; « Imprimer / Réimprimer le bon ».
- **Prix à revoir** : seulement au Catalogue, près du prix de vente (ton info) ; retiré de la Vente ; fiche produit : « Garder le prix » (`POST /products/:id/keep-price`).
- **À répartir** : repère dans les colonnes Magasin / Dépôt (page Stock), « C'est réparti » (`POST /products/:id/split-done`), levé aussi par un transfert du produit.
- **Saisies jamais négatives** : `parseDA` / `parseQuantity` rendent null pour une valeur négative (le stock, lui, peut passer sous zéro par une vente — règle 9).
- **Téléphone** : panier dans un panneau ; alertes en signes (message au toucher). **Scan rapide** : produit connu → fiche Infos produit. **Inventaire** : suggestions à cocher.
- Preuves : backend tsc/eslint, jest (+ `direct-purchase.spec.ts`) ; app analyze 0, 578 tests (+ négatifs). e2e non lancés (Docker).
- Audit sécurité (2026-11-19) : aucun bloquant ; IMPORTANTS corrigés — rejeu de l'achat direct vérifie auteur + contenu de CHAQUE réception (sinon 409, plus de faux succès d'un panier modifié), clé du payload = clé de la mutation, `existsForKey` (course en ligne / synchro → réessayer, pas de rejet définitif), audit hors ligne complet (réceptions, lignes, payé). Mineurs : audit de « Réparti », prix d'achat > 0 (DTO `@Min(1)` + écran), commentaire `pay()`, matrice `docs/permissions.md` à jour (réception libre, achat direct, keep-price, split-done). Tests : `direct-purchase.spec.ts` (rejeu), `direct-purchase.handler.spec.ts` (clé). Backend jest 180 ; app 578.
- 2026-11-19 (suite) : page « Nouvel achat » refaite (retour MEDMEDBEN : trop encombrante). Barre du haut : fournisseur + ajout de produit (Tous / Nouveau produit / Nouveau fournisseur en icônes) ; panier en TABLEAU dense, une colonne par champ (Prix d'achat · Magasin · Dépôt · À répartir · Montant), dernier produit ajouté en tête ; barre du bas fixe (total, Payé / En partie / Pas payé, dette, Valider). Téléphone : lignes sur deux rangs. Modèle `PurchaseCartLine` (store / depot / split, plus de « destination »). Captures `75`/`76` dans `test/tools/screen_captures_test.dart`. PAS de build desktop : validation sur le web d'abord (demande MEDMEDBEN).
- 2026-11-19 (suite) : BUG « le prix d'achat ne change pas après un achat, pas de repère » — le serveur mettait bien à jour `lastPurchasePriceHt` + `costChangedAt`, mais le catalogue LOCAL n'était pas relu (la descente delta ne livre un produit que 5 s après sa modification). Correctif : `CatalogActions.refreshProducts` relit les produits achetés juste après un achat en ligne (`submitPurchase`) ; après une synchro qui a confirmé des opérations, `SyncCoordinator` relance la descente du catalogue 6 s plus tard. Badge catalogue « Prix à revoir » en orange avec icône d'alerte (aussi sur mobile sans stock chargé). Test : `test/purchase_cart_test.dart`.

## 2026-11-21 — Socle commun du VPS (un Traefik + un Nginx pour tous les sites)
- `infra/proxy/` (à copier dans /opt/proxy) : Traefik (80/443, Let's Encrypt, routes en FICHIERS `traefik/dynamic/<domaine>.yml`, sans socket Docker) → Nginx unique (`nginx/conf.d/<domaine>.conf` : fichiers `sites/<domaine>/` + préfixe /api/ vers le backend de l'appli sur le réseau `proxy`). `install.sh` (réseau, acme.json 600, démarrage, `nginx -t`) ; `add-site.sh <domaine> [backend:port] [préfixe]` (génère conf + route, vérifie, recharge ; annule si invalide). README pas à pas (migration, ajout de site, retour arrière).
- gestion-magasin : `infra/docker-compose.yml` = mode socle (backend sur `proxy` alias `magasin-backend`, `TRUST_PROXY_HOPS: "2"` fixé ; service `web` = compile puis COPIE la version web dans `${SITES_DIR}/${API_DOMAIN}` et s'arrête). Ancien mode gardé : `infra/docker-compose.standalone.yml` (retour arrière). `.env.example` : `SITES_DIR`, `TRUST_PROXY_HOPS=2`.
- Preuves (Docker local) : `docker compose config` des deux compose OK ; `nginx -t` OK (site magasin + modèles statique / api) ; test de bout en bout sur réseau temporaire : `/api/test` arrive au backend avec l'URI intacte et `X-Forwarded-For` = IP client + proxy ; `/stock` → index.html ; domaine inconnu → connexion fermée ; backend arrêté → 502 propre. Traefik + certificats : NON testables hors du VPS (domaine réel requis).
- 2026-11-21 (suite) : portfolio mohamedbennabi.tech sur le socle (conf Nginx + route Traefik racine/www, www → 301, `/api/simulations` + `/api/health` → `portfolio-api:8000` avec Host=localhost, X-Forwarded retirés, 4 calculs max) ; dépôt Medben_portfolio `3e9aa87` (service `web` publie dist, API sur `proxy`). `add-site.sh <domaine> <app:port> /` = appli complète (modèle `site-app.conf.tpl`). Nom de projet figé `name: infra` dans les deux compose (volumes `infra_postgres_data` / `infra_backend_storage` partagés : aucune perte de données). README : sauvegarde pg_dump avant migration, emplacement des `.env`. Preuves : `nginx -t` OK, tests de bout en bout locaux (portfolio, mode appli), `docker compose config` → `name: infra` + `infra_postgres_data` pour les deux fichiers.
- 2026-11-23 : BASCULE FAITE sur le VPS — socle /opt/proxy démarré (proxy-traefik-1 + proxy-nginx-1), magasin relancé en mode socle (backend + postgres Up, web Exited 0 après publication dans /opt/proxy/sites/elec.mohamedbennabi.tech), `https://elec.mohamedbennabi.tech` → 200, `/api/health` → ok, volumes `infra_*` conservés, sauvegarde ~/sauvegarde-2026-11-23.sql (565 Ko). Portfolio : PAS sur ce VPS (pas de /portfolio) ; ses confs mises de côté dans /opt/proxy/en-attente/.
- 2026-11-23 : ÉTIQUETTES — contenu au choix (Nom / Prix / Code-barres, toute combinaison, au moins un) : `LabelsDto.parts` (validé : non vide, unique, valeurs connues), `renderLabels(labels, parts)` (sans code-barres : nom et/ou prix agrandis et centrés ; sans prix : nom sur 3 lignes ; un produit sans prix s'imprime si le prix n'est pas demandé ; un code illisible ne bloque plus sans code-barres). App : `labels_dialog.dart` (puces + aperçu animé 35 × 45, contenu RETENU par poste, clé `labels.parts`), carte flottante « <produit> créé · Imprimer l'étiquette » après création au catalogue (droit étiquettes requis). Preuves : backend labels.spec 6/6, labels e2e 11/11, unitaires 191/194 (import.spec = délai en parallèle, 13/13 seul), tsc + eslint OK ; app `flutter analyze` catalogue OK, `flutter test` 580 OK ; rendu PDF des 6 combinaisons vérifié à l'œil. Pas de build desktop (validation web d'abord).
- 2026-11-23 : bouton « + Étiquette » à côté de « Créer le produit » (crée puis imprime UNE étiquette, contenu retenu du poste, sans dialogue) — `FormPanelFrame.secondarySubmit`, `ProductForm.onPrintLabel`.
- 2026-11-23 : QUANTITÉ UNIQUE (décision MEDMEDBEN : dépôt ADDITIONNÉ au magasin, écrans dépôt CACHÉS, rôle Magasinier gardé). Serveur : migration `20261123090000_single_quantity` (bloc DO atomique, rejouable : tout stock hors magasin principal versé au magasin en TRANSFERT_SORTIE/ENTREE tracés, projections suivies, `splitPending` levé) + `test/single-quantity.e2e-spec.ts`. App : `core/single_stock.dart` (`depotEnabled = false`, `isStockLocationType`) ; menu Transferts, Emplacements, demandes au dépôt (rapports, accueils) cachés ; UNE quantité = `ProductStock.total` au catalogue (desktop/mobile), fiche produit (champ « Quantité », clé `champ-quantite`), vente (tuiles, rupture, infos produit), Stock (colonnes Quantité/Disponible/Vendu, fiche sans « par emplacement ») ; achat : une colonne Quantité (envoyée en `toStore`) ; perte, entrée, inventaire, réception, retour fournisseur : magasin d'office, sans champ lieu. Preuves : `flutter analyze lib` OK, `flutter test` 582 OK (16 tests adaptés au nouveau principe) ; e2e migration 1/1. Pour faire revenir le dépôt : `depotEnabled = true` (le serveur n'a rien perdu).
- 2026-11-23 : photo du produit agrandie au clic (`showPhotoViewer`, plein écran, zoom ×5).
- 2026-11-25 : PHOTOS — diagnostic VPS : 260 photos bien présentes, mais `429` (limite 120/min) à l'ouverture du catalogue + requêtes de l'app bouchées (`499`, « hors ligne »). Corrigé : `GET /products/:id/image` limité à 2 000/min ; app : 4 téléchargements à la fois (`DownloadGate`), 5 essais espacés gérés par l'app (404 non réessayé), vignette « en chargement » (animation) au lieu de « indisponible » pendant l'attente ; Nginx commun : plus de `Cache-Control: no-cache` sur `/api/` (à recopier dans /opt/proxy). App installée : photos gardées sur le poste (`data/local/photo_cache*.dart`, dossier `photos/` à côté de la base), téléchargées en arrière-plan après chaque synchro du catalogue, effacées par « Vider ce poste ». Web : page HORS CONNEXION (`web/offline.html`, message à Lokman + 0551 38 21 15) servie par `web/offline-sw.js` (ne garde QUE cette page, réseau d'abord : pas de vieille version) au lieu du dinosaure, aussi sur 502/503/504. Preuves : flutter test 590 OK, analyze OK, backend tsc/eslint OK, rendu de la page vérifié (Chrome headless).
- 2026-11-30 : VALEUR DU STOCK (ADMIN seul) : `features/stock/application/stock_value.dart` (Σ quantité × prix en centimes, au dernier prix d'achat ET au prix de vente du tarif par défaut, marge potentielle ; stock ≤ 0 hors total ; produits sans prix comptés à part) — calcul côté app, aucun changement serveur. Affichée : tableau de bord (indicateur « Valeur du stock »), page Stock (`StockValueCard` : 3 tuiles), fiche Stock d'un produit et « Infos produit » (vente) : quantité × prix. Preuves : stock_value_test 3/3 (arrondi, négatifs, sans prix), widget admin/vendeur, flutter test 594 OK.
- 2026-12-02 : ACHATS EN UNE ÉTAPE + HISTORIQUE (décisions MEDMEDBEN : « Commande à venir » RETIRÉE ; vider l'historique d'achat en gardant le stock). App : `purchases/application/purchase_history.dart` (réceptions = achats directs ET livraisons, groupées par jour, 200 dernières, `purchaseHistoryProvider(supplierId?)` relu après chaque achat) ; écran Achats = « Nouvel achat » + HISTORIQUE DES ACHATS par jour (produits, quantité × prix, total) + commandes encore ouvertes à part ; fiche fournisseur « Historique des achats » = même vue (`supplier_purchases_panel.dart`) ; « Commander » (fournisseurs) → « Acheter » (panier, fournisseur pré-choisi). `ReceptionsApi.list(supplierId:)`. Purge (à lancer par Med sur le VPS, testée en transaction annulée) : DELETE SupplierReturn, SupplierPayment (annulations d'abord), Reception, PurchaseOrder ; openingBalance = 0 ; Stock et StockMovement intacts. MOBILE : bouton Stock à l'accueil ; page Stock téléphone (`stock_mobile.dart` : 4 indicateurs compacts sur une ligne, valeur compacte, gestes en pastilles, cartes produit façon catalogue) ; historique des utilisateurs (`audit_screen.dart`) : barre « Filtres » + panneau du bas, lignes compactes (heure seule, sans badge). Preuves : flutter test 592 OK, analyze OK, rendus vérifiés (stock et historique, polices réelles).
- 2026-12-03 : SITE PUBLIC « LOOKMAN ELEC » intégré dans `site/` (Vite 8 + React 19, depuis MEDMEDBEN/lookman_site ; esbuild retiré — conflit Vite 8 —, package-lock ajouté, brouillons AI Studio exclus ; `npm run build` + `tsc` OK, rendu vérifié). Domaine prévu : lookmanelec.mohamedbennabi.tech (cas A2 de AGENT-GUIDE). Données encore EN DUR dans `site/src/data/catalog.ts` (18 produits de démonstration). LIAISON — décisions MEDMEDBEN, À NE PAS CODER AVANT SON FEU VERT (« on doit préparer des choses avant ») : même base que le logiciel ; une section « Gestion du site » DANS le logiciel ; produits publiés par une case à cocher ; les commandes du panier du site arrivent dans cette section ; AUCUNE information de stock sur le site.
