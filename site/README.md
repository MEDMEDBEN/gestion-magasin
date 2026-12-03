# `site/` — site web public, à relier au logiciel Shino Lighting

> **À toi, l'agent qui livre le site.** Ce dossier est réservé au site web que
> tu as construit. Il vit dans le même dépôt que le logiciel de gestion
> (backend NestJS + app Flutter), qui y sera ensuite relié par un autre agent.

## Où pousser

| | |
|---|---|
| Dépôt | `https://github.com/MEDMEDBEN/gestion-magasin.git` |
| Branche | **`develop`** (jamais `main`, pas de nouvelle branche) |
| Dossier | **`site/`** uniquement, à la racine du dépôt |

```bash
git clone -b develop https://github.com/MEDMEDBEN/gestion-magasin.git
cd gestion-magasin
# copier le projet du site DANS site/ (le package.json, src/, etc. directement sous site/)
git add site/
git commit -m "site: première version du site web"
git pull --rebase origin develop && git push origin develop
```

## Règles

1. **Ne touche à rien en dehors de `site/`** : `app/`, `backend/`, `infra/`, `docs/`, `installer/`, `CLAUDE.md`, etc. appartiennent au logiciel.
2. **Aucun secret dans git** : pas de `.env`, de clé d'API ni de mot de passe. Livre un `site/.env.example` avec les noms des variables et un commentaire sur chacune.
3. Ajoute un `site/.gitignore` qui exclut `node_modules/`, le dossier de build (`dist/`, `.next/`, `build/`…) et `.env`.
4. Garde ce `README.md` et **complète la section « Le site livré »** ci-dessous.
5. Hébergement : le site tournera sur le VPS de Med, derrière son Traefik et son Nginx communs. Les règles sont dans [`infra/proxy/AGENT-GUIDE.md`](../infra/proxy/AGENT-GUIDE.md). Ne crée **ni** Traefik, **ni** Nginx, **ni** `ports:` dans un compose ; si tu livres un `Dockerfile`, il construit le site, sans plus.

## Ce que le logiciel pourra fournir au site (pour la liaison)

Le logiciel expose une API REST sous `https://elec.mohamedbennabi.tech/api/…`
(produits, prix, stock, catégories, photos…), aujourd'hui **authentifiée**
(comptes du magasin). Sa liaison avec le site (catalogue public, disponibilité,
demandes de devis, commandes…) sera faite ensuite, côté logiciel. Ne code
donc **pas** d'appel direct à l'API existante : prévois plutôt, dans le site,
**une couche de données isolée** (ex. `src/lib/catalog.ts`, `src/data/…`) que
la liaison remplacera, et décris-la ci-dessous.

## Le site livré (à remplir par l'agent du site)

- **Technologie** : Vite 8 + React 19 + TypeScript + Tailwind CSS v4 + Motion (`motion/react`) + Lucide React + WebGL natif pour la scène interactive d'ouverture.
- **Lancer en local** : `npm install` puis `npm run dev` (lance Vite sur le port `3000`).
- **Construire** : `npm run build` (`vite build`), génère le dossier statique **`dist/`** (incluant `dist/src/assets/` copié automatiquement par le plugin Vite dans `vite.config.ts`).
- **Type d'hébergement** : Statique — **Cas A (A2)** de `infra/proxy/AGENT-GUIDE.md` (build multi-étapes dans `Dockerfile` vers `/out`, copie ponctuelle dans `/opt/proxy/sites/<domaine>/` via `docker-compose.yml`, aucun serveur permanent).
- **Domaine prévu** : `lookman-elec.mohamedbennabi.tech` (ou le sous-domaine/domaine final configuré dans `docker-compose.yml` et `DEPLOY.md`).
- **Pages** : SPA multi-vues côté client (`TopBar` / `App.tsx`) :
  - `Accueil` (`home`) : scène d'ouverture interactive WebGL (`HeroUnmask`), carrousel automatique « Tendances en place » (`TrendingCarousel`), catalogue filtrable/triable (`ShopSection`), carrousel « Le système en place » Chambres & Salons (`ConceptPreviewSection`).
  - `Boutique` (`boutique`) : grille catalogue complète avec recherche, filtres par catégorie (`Suspensions`, `Appliques`, `Lampes à poser`, `Spots`, `Appareillage`) et tri (Sélection, Prix croissant/décroissant, Lumens).
  - `En place` (`journal`) : galerie interactive Chambres & Salons + présentation technique des matières (`ArticlePage`).
  - `Fiches` (`produit`) : fiche détaillée (`ProductDetailPage`) avec choix de finition, quantité, caractéristiques techniques et produits associés.
  - Tiroir `Panier` (`CartDrawer`) : gestion des quantités, calcul du seuil de livraison offerte et formulaire de validation de commande (nom, téléphone, wilaya).
- **Données affichées et leur source actuelle** : Toutes les données statiques (18 produits répartis en 5 catégories, prix en DA, flux lumineux, températures K, finitions, fiches techniques, scènes du carrousel Chambres/Salons, pièces interactives du hero, chapitres et spécifications matières, seuil de livraison et formateur `formatDA`) sont regroupées dans une unique couche isolée : **`src/data/catalog.ts`** (et `src/components/TrendingCarousel.tsx` qui référence les IDs produits de `catalog.ts`). Les visuels locaux se trouvent dans **`src/assets/images/`**. Aucun appel à l'API du logiciel n'est effectué.
- **Ce que le site attend du logiciel** :
  1. Un endpoint public `GET /api/...` retournant le catalogue public (produits actifs, catégories, prix en DA, disponibilité/stock, finitions, attributs optiques/électriques, photos).
  2. Optionnellement, un endpoint public pour les mises en scène / produits tendances.
  3. Un endpoint public `POST /api/...` pour soumettre une commande ou demande de devis depuis `CartDrawer` (lignes produit + finition + quantité, nom complet, téléphone, wilaya) et recevoir une référence de suivi.
- **Variables d'environnement** : Voir `site/.env.example` (aucun secret requis pour le fonctionnement statique actuel ; variables optionnelles prévues pour la liaison et le build).
