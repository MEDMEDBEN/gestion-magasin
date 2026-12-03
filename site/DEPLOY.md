# Déploiement — Cas A (A2 : site statique compilé vers /opt/proxy/sites)

Ce site est une SPA statique Vite + React compilée vers `/out` puis copiée dans `/opt/proxy/sites/lookman-elec.mohamedbennabi.tech`. Aucun conteneur serveur ne reste actif, et aucun port n'est publié.

## Déploiement initial

```bash
# 0. DNS : enregistrement A  lookman-elec.mohamedbennabi.tech → IP du VPS
dig +short lookman-elec.mohamedbennabi.tech

# 1. Récupérer le dépôt (branche develop) et entrer dans site/
git clone -b develop https://github.com/MEDMEDBEN/gestion-magasin.git /gestion-magasin   # déjà fait sur le VPS : sinon, git pull
cd /gestion-magasin/site
cp .env.example .env && nano .env

# 2. Construire et publier les fichiers statiques dans /opt/proxy/sites/
docker compose up -d --build --remove-orphans

# 3. Déclarer le site au socle (UNE seule fois) : conf FOURNIE (elle relaie
#    /api/storefront/ vers le logiciel et ferme le reste de l'API)
cp /gestion-magasin/infra/proxy/nginx/conf.d/lookman-elec.mohamedbennabi.tech.conf /opt/proxy/nginx/conf.d/
cp /gestion-magasin/infra/proxy/traefik/dynamic/lookman-elec.mohamedbennabi.tech.yml /opt/proxy/traefik/dynamic/
cd /opt/proxy && docker compose exec nginx nginx -t && docker compose exec nginx nginx -s reload

# 4. Vérifier
curl -I https://lookman-elec.mohamedbennabi.tech
```

## Mise à jour

```bash
cd /gestion-magasin
git pull origin develop
cd site
docker compose up -d --build --remove-orphans
```

## Sauvegarde

Aucune base de données locale : toutes les données sont statiques (ou fournies ultérieurement par le logiciel de gestion).

## Dépannage

| Symptôme | Cause probable | Vérifier |
|---|---|---|
| Certificat refusé / site injoignable en HTTPS | DNS pas encore propagé | `dig +short lookman-elec.mohamedbennabi.tech` ; `cd /opt/proxy && docker compose logs --tail=50 traefik` |
| **404** sur une route ou page blanche | Dossier `/opt/proxy/sites/<domaine>` vide ou non déclaré | `ls -la /opt/proxy/sites/lookman-elec.mohamedbennabi.tech` ; relancer `docker compose up -d --build` dans `site/` |
| Boucle de redirection https | Mauvaise règle proxy | Vérifier `/opt/proxy/nginx/conf.d/lookman-elec.mohamedbennabi.tech.conf` |
