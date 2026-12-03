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

- **Technologie** : (ex. Vite + React, Next.js, Astro, HTML statique…)
- **Lancer en local** : (commandes)
- **Construire** : (commande, dossier produit)
- **Type d'hébergement** : statique / rendu serveur (cas A ou C de `AGENT-GUIDE.md`)
- **Domaine prévu** : (ex. `shino-lighting.com`, `www.…`)
- **Pages** : (liste)
- **Données affichées et leur source actuelle** : (produits en dur ? fichier JSON ? où ?)
- **Ce que le site attend du logiciel** : (catalogue, prix, stock, photos, formulaire de contact/devis, commande…)
- **Variables d'environnement** : (voir `.env.example`)
