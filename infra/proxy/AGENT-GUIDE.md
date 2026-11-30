# Guide agent : préparer un projet pour le VPS de Med

> **À toi, l'agent qui construit cette app ou ce site.** Ce fichier décrit
> l'infrastructure du VPS où ton projet sera hébergé, et ce que tu dois livrer
> pour qu'il s'y branche. Lis-le en entier, puis **choisis le cas qui
> correspond à ton projet** (§ 3) et applique-le. Ne change pas
> l'infrastructure commune : adapte ton projet à elle.

---

## 1. L'infrastructure du VPS (déjà en place, ne pas la recréer)

```
Internet ──► Traefik (seul sur les ports 80 et 443, HTTPS Let's Encrypt automatique)
                └──► Nginx commun (un fichier de config par domaine)
                       ├─ fichiers statiques → /opt/proxy/sites/<domaine>/
                       └─ proxy_pass          → conteneurs sur le réseau Docker « proxy »
```

| Élément | Détail |
|---|---|
| Machine | VPS Linux, Docker + Docker Compose v2, utilisateur root |
| Socle | `/opt/proxy` : `docker-compose.yml` (Traefik v3.6 + `nginx:1.27-alpine`) |
| Réseau commun | réseau Docker **externe** nommé `proxy` |
| HTTPS | Traefik. Certificats auto au 1er accès, http→https, HSTS. **Ton projet ne gère jamais TLS.** |
| Routes HTTPS | `/opt/proxy/traefik/dynamic/<domaine>.yml` (une par domaine, toutes vers Nginx) |
| Sites | `/opt/proxy/nginx/conf.d/<domaine>.conf` |
| Fichiers servis | `/opt/proxy/sites/<domaine>/` (monté en lecture seule dans Nginx sous `/srv/sites/`) |
| Ajout d'un site | `/opt/proxy/add-site.sh <domaine> [backend:port] [préfixe]` (teste `nginx -t`, annule si erreur) |
| Projets | chacun dans son dossier (ex. `/gestion-magasin`, `/portfolio`, `/<projet>`), son propre `docker-compose.yml` et son `.env` |
| Domaine principal | `mohamedbennabi.tech` (sous-domaines : `<nom>.mohamedbennabi.tech`) |

**Comportements fixes du Nginx commun** (à respecter dans ton code) :
- Taille max d'une requête : **10 Mo** (`client_max_body_size 10m`).
- Délai max d'une réponse backend : **120 s**.
- WebSocket supporté (en-têtes `Upgrade` / `Connection` transmis).
- Il transmet `Host`, `X-Real-IP`, `X-Forwarded-For` (IP du client + proxys) et `X-Forwarded-Proto: https`.
  ➜ Ton backend est derrière **2 proxys** (Traefik puis Nginx). Pour lire la vraie IP du client, fais confiance à 2 sauts (Express : `app.set('trust proxy', 2)` ; Django/FastAPI : équivalent).
- Gzip actif pour js/css/json/svg/wasm.
- Un domaine inconnu reçoit une connexion fermée.

---

## 2. Règles NON NÉGOCIABLES pour ton projet

1. **Aucune ligne `ports:`** dans ton `docker-compose.yml`. Les ports 80 et 443 appartiennent à Traefik. Publier un port casse le VPS ou expose ton service sans HTTPS.
2. **Pas de Traefik, Nginx, Caddy ni certbot** dans ton projet : le socle s'en charge.
3. Le conteneur qui reçoit le trafic rejoint le réseau externe `proxy` avec un **alias UNIQUE** sur le VPS : `<projet>-backend`, `<projet>-web`… Jamais un nom générique comme `api`, `backend` ou `app`.
4. **La base de données ne va JAMAIS sur le réseau `proxy`.** Elle reste sur le réseau `default` de ton projet.
5. Les secrets vont dans un `.env` à côté de ton compose, **jamais dans git**. Livre un `.env.example` sans valeurs réelles.
6. Données persistantes = **volumes nommés**. Fige le nom du projet (`name: <projet>`) en tête du compose : les volumes s'appellent alors toujours `<projet>_<volume>`, même si le dossier est déplacé.
7. `restart: unless-stopped` sur les services qui doivent tourner.
8. Services lourds : mets des limites (`mem_limit`, `cpus`), car tous les projets partagent la machine.
9. L'app est servie **à la racine** de son domaine (`https://<domaine>/`), pas dans un sous-dossier. Les appels API passent en **même origine** (`/api/...`), donc pas de CORS à gérer.
10. Tu ne lances rien sur le VPS. Tu livres des fichiers et des **commandes** que Med exécutera.

---

## 3. Choisis TON cas

| Ton projet | Cas |
|---|---|
| Site sans serveur : HTML/CSS/JS, Vite/React/Vue/Svelte/Angular compilé, Flutter web, doc, portfolio | **A** |
| Front compilé (SPA) **+** une API à toi sous un préfixe (`/api/`) | **B** |
| Appli qui rend elle-même ses pages : Next.js/Nuxt/SvelteKit (SSR), Django, Rails, Laravel, WordPress, Odoo… | **C** |
| API seule sur son propre sous-domaine (`api.xxx`) | **C** (tout le domaine vers le conteneur) |
| Tâches de fond seules (cron, worker, bot) sans accès web | **D** |

### Cas A : site statique

Deux façons de livrer les fichiers. **Préfère A2** si le site se compile.

**A1 (simple)** : Med copie le dossier compilé dans `/opt/proxy/sites/<domaine>/`.

**A2 (recommandé)** : un service `web` **construit** le site puis **copie** le résultat dans le dossier servi, et s'arrête. Aucun serveur ne tourne dans ton projet.

```yaml
name: monsite
services:
  web:
    build: .                     # Dockerfile multi-étapes : build → /out
    restart: "no"
    network_mode: none
    entrypoint: ["sh", "-c", "cp -a /out/. /dest/ && echo 'Site publié.'"]
    volumes:
      - "${SITES_DIR:-/opt/proxy/sites}/monsite.mohamedbennabi.tech:/dest"
```
```dockerfile
# Dockerfile (exemple Vite) — la dernière étape contient le site dans /out
FROM node:22-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build
FROM alpine:3.20
COPY --from=build /app/dist /out
```
Déclaration côté socle : `./add-site.sh monsite.mohamedbennabi.tech`.

> La conf générée est celle d'une **SPA** : une URL inconnue renvoie `index.html`.
> Pour un site **multi-pages** avec une vraie page 404, livre la conf Nginx
> voulue (§ 5) : `try_files $uri $uri/ =404; error_page 404 /404.html;`.

### Cas B : SPA + API sous `/api/`

```yaml
name: shop
services:
  backend:
    build: ./backend
    restart: unless-stopped
    env_file: .env
    depends_on:
      db: { condition: service_healthy }
    networks:
      default: {}
      proxy:
        aliases: [shop-backend]          # nom UNIQUE sur le VPS
  web:                                   # publication du front (comme A2)
    build: ./frontend
    restart: "no"
    network_mode: none
    entrypoint: ["sh", "-c", "cp -a /out/. /dest/ && echo 'Front publié.'"]
    volumes:
      - "${SITES_DIR:-/opt/proxy/sites}/shop.mohamedbennabi.tech:/dest"
  db:
    image: postgres:16-alpine
    restart: unless-stopped
    env_file: .env
    volumes: [db_data:/var/lib/postgresql/data]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $${POSTGRES_USER} -d $${POSTGRES_DB}"]
      interval: 5s
      retries: 20
    # PAS sur le réseau proxy
networks:
  proxy:
    name: proxy
    external: true
volumes:
  db_data:
```
- Le backend écoute en HTTP sur un port interne (ex. 3000) et sur `0.0.0.0`, et répond aux chemins **avec** le préfixe (`/api/...`) : Nginx transmet l'URI telle quelle.
- Le front appelle l'API en relatif : `/api/...`.
- Déclaration côté socle : `./add-site.sh shop.mohamedbennabi.tech shop-backend:3000` (préfixe `/api/` par défaut ; autre préfixe en 3ᵉ argument).

### Cas C : l'appli sert tout (SSR, CMS, API seule)

```yaml
name: blog
services:
  app:
    build: .
    restart: unless-stopped
    env_file: .env
    networks:
      default: {}
      proxy:
        aliases: [blog-app]
  # base éventuelle : sur « default » seulement
networks:
  proxy:
    name: proxy
    external: true
```
- L'app écoute sur `0.0.0.0:<port>` (pas `127.0.0.1`, sinon Nginx ne la joint pas).
- Elle doit savoir qu'elle est en HTTPS derrière un proxy : URL publique `https://<domaine>`, confiance aux en-têtes `X-Forwarded-*` (2 proxys).
- Déclaration côté socle : `./add-site.sh blog.mohamedbennabi.tech blog-app:3000 /` (le `/` final = tout le domaine vers le conteneur).

### Cas D : sans accès web

Aucun réseau `proxy`, aucun `add-site.sh`. Un compose normal, sans `ports:`, avec `restart: unless-stopped`.

---

## 4. Ce que tu DOIS livrer dans le dépôt du projet

1. `docker-compose.yml` conforme au § 2 et à ton cas.
2. `Dockerfile` (multi-étapes, image finale minimale, sans outils de build).
3. `.env.example` : toutes les variables, sans valeurs réelles, avec un commentaire par ligne.
4. `.gitignore` qui exclut `.env`.
5. **`DEPLOY.md`** avec, dans cet ordre, les commandes exactes pour Med :
   ```bash
   # 0. DNS : enregistrement A  <domaine> → IP du VPS (vérifier : dig +short <domaine>)
   # 1. Récupérer le projet
   git clone <url-du-dépôt> /<projet> && cd /<projet>
   cp .env.example .env && nano .env
   # 2. Lancer
   docker compose up -d --build --remove-orphans
   # 3. Déclarer le site au socle (UNE seule fois)
   cd /opt/proxy && ./add-site.sh <domaine> [<alias>:<port>] [<préfixe>]
   # 4. Vérifier
   curl -I https://<domaine>
   ```
   plus la **mise à jour** (`git pull && docker compose up -d --build --remove-orphans`), la **sauvegarde** si le projet a une base (`docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB"' > ~/sauvegarde-<projet>-$(date +%F).sql`) et le **dépannage** (§ 6).
6. Si ton projet a besoin d'une conf Nginx particulière (plusieurs préfixes, réécriture d'en-tête, limites, vraie page 404), livre-la dans `deploy/nginx/<domaine>.conf` (§ 5) et indique dans `DEPLOY.md` de la copier dans `/opt/proxy/nginx/conf.d/` **au lieu** d'utiliser `add-site.sh` pour la partie Nginx. La route Traefik reste à créer : `cp /opt/proxy/templates/router.yml.tpl` en remplaçant `__DOMAIN__` et `__ROUTER__`, ou lancer `add-site.sh` puis remplacer son `.conf`.

---

## 5. Écrire une conf Nginx sur mesure (si nécessaire)

Modèle de départ, à adapter :

```nginx
server {
    listen 80;                                  # TOUJOURS 80 : Traefik fait le HTTPS
    server_name monapp.mohamedbennabi.tech;
    root /srv/sites/monapp.mohamedbennabi.tech; # si fichiers statiques

    include /etc/nginx/snippets/security-headers.conf;

    location /api/ {
        # Variable + pas de chemin après l'hôte : adresse relue à chaque appel
        # (backend arrêté = 502, Nginx ne plante pas) et URI transmise telle quelle.
        set $backend http://monapp-backend:3000;
        proxy_pass $backend;
        include /etc/nginx/snippets/proxy.conf;
    }

    include /etc/nginx/snippets/spa.conf;       # SPA ; sinon : location / { try_files $uri $uri/ =404; }
}
```
Pièges connus :
- **Toujours** `set $backend …; proxy_pass $backend;`. Un `proxy_pass http://nom:port;` direct empêche **tout** Nginx de démarrer si ton conteneur est arrêté.
- Un `add_header` posé dans un `location` **annule** ceux du `server`. Si tu en ajoutes un, remets les en-têtes de sécurité utiles.
- Pas de `Cache-Control: no-cache` global qui toucherait l'API : il empêcherait le cache des images servies par l'API.
- Le nom dans `set $backend` = l'**alias** déclaré sur le réseau `proxy`.
- Après modification : `docker compose exec nginx nginx -t && docker compose exec nginx nginx -s reload` (dans `/opt/proxy`).

---

## 6. Dépannage (à recopier dans ton `DEPLOY.md`)

| Symptôme | Cause probable | Vérifier |
|---|---|---|
| Certificat refusé / site injoignable en HTTPS | DNS pas encore propagé | `dig +short <domaine>` ; `cd /opt/proxy && docker compose logs --tail=50 traefik` |
| **502** Bad Gateway | conteneur arrêté, mauvais alias ou mauvais port, app sur 127.0.0.1 | `docker compose ps` ; `docker network inspect proxy \| grep -i <alias>` |
| **404** sur `/api/...` | le backend n'attend pas le préfixe `/api` | Nginx transmet l'URI complète |
| **413** à l'envoi d'un fichier | plus de 10 Mo | réduire ou compresser côté client |
| **429** | anti-abus du backend (limite par IP) | relever la limite des routes très appelées (ex. images) |
| Boucle de redirection https | l'app force https elle-même sans lire `X-Forwarded-Proto` | faire confiance aux en-têtes du proxy |
| Mauvaise IP client dans les logs | confiance proxy mal réglée | 2 sauts : Traefik puis Nginx |

---

## 7. Checklist finale (coche tout avant de rendre ton travail)

- [ ] Cas choisi (A / B / C / D) et écrit en tête de `DEPLOY.md`.
- [ ] Aucune ligne `ports:` ; pas de Traefik, Nginx ou certbot dans le projet.
- [ ] Réseau `proxy` externe + alias unique (cas B et C) ; base hors de `proxy`.
- [ ] `name: <projet>` en tête du compose ; volumes nommés pour les données.
- [ ] App en écoute sur `0.0.0.0`, chemins avec préfixe, URLs relatives côté front.
- [ ] Confiance à 2 proxys ; aucune configuration TLS dans l'app.
- [ ] `.env.example` complet, `.env` ignoré par git, aucun secret en dur.
- [ ] `DEPLOY.md` : DNS, clone, `.env`, `up -d --build`, `add-site.sh`, vérification, mise à jour, sauvegarde, dépannage.
- [ ] `docker compose config` passe sans erreur (avec un `.env` d'exemple).
