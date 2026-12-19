# Matrice de permissions CRUD — **VALIDÉE le 2026-09-09**

> 3 rôles : **Admin**, **Vendeur/Caissier**, **Magasinier**. Un membre peut cumuler des fonctions **en recevant plusieurs rôles**.
> Cette matrice est **validée et fait foi**. Les guards backend la reflètent exactement — toute
> évolution passe d'abord par ce fichier, puis par `backend/src/common/permissions.ts`.
> Légende : ✅ autorisé · ❌ interdit · 👁️ lecture seule · ⚠️ soumis à validation admin.

## Règles fermes (validées — non négociables)

1. **Tarifs : ADMIN uniquement.** Le vendeur voit et applique les tarifs ; il ne modifie aucun tarif, seulement le
   prix d'une ligne au moment de la vente (règle 2).
2. **Aucune remise libre du vendeur.** La remise sur ligne (`sale.discount`) est réservée à l'ADMIN. **Mais le prix
   unitaire d'une ligne est modifiable en vente** par le vendeur comme par l'admin (décision 2026-09-22), jamais sous
   le dernier prix d'achat (sans coût connu : jamais sous le plus bas de ses tarifs — provisoire, à revoir plus tard ; ni coût ni tarif : pas de vente tant que l'admin n'a pas fixé un prix — validé par MEDMEDBEN le 2026-09-22) ; tracé pour l'admin (`tariffPriceHt` + Historique).
3. **Vente à crédit** : autorisée au vendeur, strictement **dans la limite de `Customer.creditLimit`**
   fixée par l'admin. **Défaut = 0, donc pas de crédit** tant que l'admin n'a pas relevé le plafond.
4. **Commandes fournisseurs** : créées et modifiées par l'**ADMIN et le MAGASINIER**.
5. **Confirmation / annulation d'une commande : ADMIN seul.**

### Traduction technique (source unique : `backend/src/common/permissions.ts`)

| Règle | Permission | Rôles porteurs |
|---|---|---|
| Prix des produits (dont le prix d'achat INITIAL, P1 bis n°21f) ; tarifs eux-mêmes (Paramètres) ADMIN seul par leur garde de rôle | `price.manage` | ADMIN, MAGASINIER (depuis le 2026-10-11) |
| Pas de remise libre | `sale.discount` | ADMIN |
| Vente à crédit plafonnée | `sale.credit` | ADMIN, VENDEUR |
| Commande fournisseur | `purchase.create` | ADMIN, MAGASINIER |
| Confirmation commande | `purchase.confirm` | ADMIN |
| Clôture du reliquat d'une commande partiellement reçue | `purchase.confirm` | ADMIN |

Le plafond `Customer.creditLimit` est un **entier en centimes**, `@default(0)` dans le schéma Prisma :
un client neuf ne peut donc pas acheter à crédit tant que l'admin n'a rien fixé.

**Cumul = par RÔLES, jamais par permission « à la carte »** (décision de MEDMEDBEN, 2026-09-13).
Un membre qui cumule des fonctions reçoit **plusieurs rôles** ; ses permissions effectives sont
l'union de celles de ses rôles. Il n'existe plus de permission accordée individuellement.
Raison : les guards exigent RÔLE **et** permission, donc une permission à la carte n'avait d'effet
que sur 2 cas — dont VENDEUR + `supplier.read`, qui contredisait la présente matrice (« vendeur :
aucun accès fournisseurs »). Conséquence technique : le champ `extraPermissions` n'existe plus
(refusé en 400) et la table `_UserPermissions` n'est plus ni lue ni écrite (conservée en base,
aucune migration destructive sans confirmation).

## Produits / Catégories / Emplacements
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Consulter | ✅ | ✅ | ✅ |
| Créer / modifier produit (prix de vente et prix d'achat initial compris — décision MEDMEDBEN du 2026-10-11) | ✅ | ❌ | ✅ (`product.write` + `price.manage`) |
| Désactiver produit | ✅ | ❌ | ❌ |
| Modifier prix / tarifs | ✅ | ❌ | ❌ |
| Voir les prix / tarifs | ✅ | ✅ (lecture directe) | 👁️ |
| Voir le coût d'achat (marge) | ✅ | 👁️ (`cost.read`, décision du 2026-09-22 : c'est son plancher de prix) | 👁️ (`cost.read`) |
| Gérer emplacements dépôt | ✅ | ❌ | ✅ |

## Boutique en ligne (site public — décision MEDMEDBEN du 2026-12-03)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Créer / modifier / publier les fiches produit du site (`site.publish`) | ✅ | ✅ | ❌ |
| Commandes du site (`site.orders`) | ✅ | ✅ | ❌ |
| Vitrine, promos générales, indicateurs, réglages, liste noire du site (`site.manage`) | ✅ | ❌ | ❌ |
| Consulter la vitrine publique (`/api/storefront`, sans compte) | tous les visiteurs du site : fiches PUBLIÉES seulement, jamais le stock ni le coût | | |

## Stock / Mouvements
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Consulter stock magasin | ✅ | ✅ | ✅ |
| Consulter stock dépôt | ✅ | 👁️ | ✅ |
| Ajustement d'inventaire | ✅ | ❌ | ⚠️ (crée, validé par admin) |
| Perte / casse | ✅ | ❌ | ⚠️ |

## Ventes / Caisse
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Créer une vente | ✅ | ✅ | ❌ |
| Appliquer une remise sur ligne | ✅ | ❌ | ❌ |
| Vendre à crédit | ✅ | ✅ (dans la limite du client fixée par l'admin) | ❌ |
| Fixer l'échéance d'une vente à crédit | ✅ | ✅ (obligatoire, aujourd'hui ou plus tard) | ❌ |
| Émettre une facture (n° légal) | ✅ | ✅ | ❌ |
| Annuler une vente validée | ✅ | ❌ | ❌ |
| Ouvrir / clôturer une caisse | ✅ | ✅ (sa caisse) | ❌ |
| Voir le rapport Z | ✅ | 👁️ (sa session) | ❌ |
| Lister TOUTES les caisses (`GET /cash-sessions`) | ✅ (`cash.report.read`) | ❌ | ❌ |

> **Décisions MEDMEDBEN du 2026-09-16 (appliquées le 2026-09-17)**
> - **Annulation d'un paiement = CONTRE-PASSATION, jamais suppression** (règle 7) : ADMIN seul, motif obligatoire,
>   une seule fois par paiement, et une contre-passation ne se contre-passe pas. Les espèces repassent par la caisse
>   OUVERTE de l'admin (sortie pour un règlement client rendu, entrée pour un paiement fournisseur récupéré) ; un
>   paiement fournisseur fait hors caisse ne touche pas la caisse. Aucune permission nouvelle : `customer.payment.create`
>   / `supplier.payment.create` + rôle ADMIN.
> - **Liste des caisses** : réservée à l'ADMIN (`cash.report.read`). Le vendeur ne voit toujours que SA session.
> - **Échéance** : obligatoire dès qu'une vente laisse du crédit ; la fiche client expose le montant EN RETARD.
> - **Toute écriture** (argent, stock, catalogue, comptes) relit les droits EN BASE via le guard global
>   `FreshAccessGuard` — un compte désactivé ou rétrogradé perd l'accès immédiatement, sans attendre l'expiration du token.

## Clients / Fournisseurs / Dettes
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Consulter clients | ✅ | ✅ | 👁️ |
| Créer / modifier client | ✅ | ✅ | ❌ |
| Supprimer un client (= désactiver `isActive:false`, historique gardé ; refusé 409 tant que sa dette ou son avoir ≠ 0) | ✅ | ❌ (403) | ❌ |
| Fixer le tarif et le plafond de crédit d'un client | ✅ (`price.manage`) | ❌ | ❌ |
| Voir le total acheté / payé d'un client (un chiffre d'affaires) | ✅ | ❌ (`null`) | ❌ (`null`) |
| Historique des ventes (`GET /sales`, recherche `q`, export, retours) | ✅ toutes, toute période | ✅ les SIENNES, **du jour seulement** (période ignorée, décision du 2026-12-19) | ❌ |
| Annuler une vente (`POST /sales/:id/cancel`) | ✅ (`sale.cancel`) | ❌ | ❌ |
| Retour client partiel / facture d'avoir (`POST /sales/:id/returns`) | ✅ | ✅ sur SES ventes (2026-12-19) | ❌ |
| Retour libre sans bon (`POST /sales/returns`) | ✅ | ✅ (2026-12-19) | ❌ |
| Annuler un retour (`POST /sales/returns/:id/cancel`) | ✅ | ✅ ses retours (2026-12-19) | ❌ |
| Modifier un bon (`PUT /sales/:id`), à toute date, y compris le baisser | ✅ tous | ✅ SES bons (2026-12-19 : plus de délai de 3 jours) | ❌ |
| Corriger l'encaissé d'un bon (`PUT /sales/:id/paid`), même avec retours, jusqu'à 0 | ✅ tous | ✅ SES bons (2026-12-19) | ❌ |
| Entrée / sortie / prélèvement d'espèces sur SA caisse ouverte (`POST /cash-sessions/:id/movements`) | ✅ (toutes les caisses) | ✅ (`cash.session.manage`, la sienne) | ❌ |
| Enregistrer paiement client | ✅ | ✅ | ❌ |
| Consulter l'historique des règlements d'un client | ✅ | ✅ | 👁️ |
| Contre-passer un règlement client | ✅ | ❌ | ❌ |
| Relevé de compte client PDF/Excel/CSV (`GET /customers/:id/statement`, P1 bis n°21n) | ✅ (`customer.read`, droits relus) | ❌ (tout le CA du client) | ❌ |
| Consulter fournisseurs | ✅ | ❌ | 👁️ (`supplier.read`) |
| Gérer fournisseurs (créer, modifier la fiche — décision du 2026-10-13 ; reprise de dette `openingBalance` et suppression `isActive` : ADMIN seul, 403) | ✅ | ❌ | ✅ |
| Supprimer un fournisseur (= désactiver, historique gardé ; refusé 409 tant qu'il reste à payer, un trop-payé ou une commande en cours) | ✅ | ❌ | ❌ (403) |
| Enregistrer paiement fournisseur | ✅ | ❌ | ❌ |
| Consulter l'historique des paiements fournisseur | ✅ | ❌ | 👁️ (`supplier.read`) |
| Indicateurs fournisseur (`GET /suppliers/:id/stats` : produits fournis, ponctualité, prix d'achat) | ✅ | ❌ | 👁️ (`supplier.read`) |
| Contre-passer un paiement fournisseur | ✅ | ❌ | ❌ |
| Relevé de compte fournisseur (`GET /suppliers/:id/statement`, P1 bis n°21n) | ✅ | ❌ | 👁️ (`supplier.read`, droits relus) |

## Achats / Réceptions
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Créer / modifier commande fournisseur | ✅ | ❌ | ✅ |
| Confirmer / annuler commande | ✅ | ❌ | ❌ |
| Réceptionner (partielle incluse) sur une commande confirmée | ✅ | ❌ | ✅ |
| Lire une photo de facture (`POST /receptions/scan-invoice`, P2 n°24 — lignes proposées, rien d'écrit) | ✅ | ❌ | ✅ (`reception.create`) |
| Préparer des commandes BROUILLON depuis le réapprovisionnement (`POST /replenishment/orders`, P2 n°22) ; message au fournisseur (`GET /purchase-orders/:id/message`) | ✅ | ❌ | ✅ (`purchase.create`) |
| Retour de marchandise au fournisseur (`POST /supplier-returns`, bon RF) | ✅ (`reception.create`) | ❌ | ✅ (`reception.create`) |
| Réceptionner **hors commande** (« réception libre », décision MEDMEDBEN du 2026-11-07) | ✅ | ❌ (sauf achat à un CONFRÈRE, voir ci-dessous) | ✅ (`reception.create`) |
| **Achat direct** `POST /purchases/direct` (2026-11-19) : panier → stock (une réception par lieu) + dette ; synchro `PURCHASE_ORDER` | ✅ | ❌ | ✅ (`reception.create`) |
| Payer le fournisseur DANS l'achat ou la réception (`paidAmount` / `payment`) — hors caisse depuis le 2026-11-19 | ✅ (`supplier.payment.create`) | ❌ | ❌ (403, toute l'opération annulée) |
| « Garder le prix » malgré un prix d'achat changé (`POST /products/:id/keep-price`) | ✅ | ❌ | ✅ (`price.manage`) |
| « C'est réparti » (`POST /products/:id/split-done`, stock acheté en total) | ✅ | ❌ | ✅ (`stock.read.warehouse`) |

**Décisions du 2026-09-20 (audit sécurité de P0 #7)**
- **Le prix d'achat vient de la commande confirmée**, jamais du bon de réception : l'admin engage le prix en
  confirmant, le magasinier constate les quantités. Le prix envoyé sur une ligne rattachée à une commande est
  ignoré. Il ne sert que sur une réception hors commande.
- **La réception hors commande est réservée à l'ADMIN** : sans commande, elle crée du stock, de la dette
  fournisseur et un coût d'achat sans qu'aucun administrateur n'ait rien engagé — c'est un achat complet.
  Le magasinier crée d'abord la commande, l'admin la confirme, puis la réception suit le chemin normal.
- Les lectures de réceptions (`GET /receptions`) portent la permission `reception.create` : la matrice
  n'accorde « Réceptionner » qu'à l'admin et au magasinier et ne prévoit pas de droit de lecture distinct.

## Vente — décisions MEDMEDBEN du 2026-10-12
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Remise sur TOUTE la facture (`discountAmount` de `POST /sales`, répartie sur les lignes, jamais sous le coût d'achat → 422 `PRICE_BELOW_COST`) | ✅ | ✅ (`sale.create`) | ❌ |
| Voir le profit d'une vente (`SaleDto.profitHt`) et la marge de l'historique (`summary.marginHt`) | ✅ | ❌ (`null` dans la réponse, décision du 2026-12-19 ; le coût figé `costHt` des lignes reste) | ❌ (pas d'accès aux ventes) |
| Choisir un fournisseur comme acheteur (`GET /confreres/suppliers` : nom et téléphone seulement ; `POST /confreres/suppliers/:id/customer` : fiche client liée, comme un confrère) | ✅ | ✅ (`sale.create` + `customer.write`) | ❌ (403) |

La remise PAR LIGNE reste réservée à l'admin (`sale.discount`). L'acheteur (passager, client, confrère,
fournisseur) se choisit à chaque vente avant d'encaisser (règle d'écran, l'API ne l'impose pas : une vente sans
client reste une vente comptant).

## Confrères (ajouté le 2026-10-08)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Liste et soldes (`GET /confreres` : il me doit / je lui dois / net) | ✅ (`customer.read`) | ✅ (`customer.read`) | ❌ (403) |
| Nouveau confrère (`POST /confreres` : crée sa fiche client ET sa fiche fournisseur liée) | ✅ (`customer.write`) | ✅ (`customer.write`) | ❌ (403) |
| Achat / échange (`POST /confreres/:id/deals` : réception hors commande au magasin + vente à crédit) | ✅ (`sale.create`) | ✅ (`sale.create`, prix d'achat jamais sous le coût actuel) | ❌ (403) |
| Vente au confrère (panier `POST /sales`, hors ligne compris) : crédit SANS plafond, échéance facultative | ✅ | ✅ (`sale.credit`) | ❌ |
| Encaisser un règlement du confrère | ✅ | ✅ | ❌ |
| Verser un règlement AU confrère (paiement fournisseur) | ✅ | ❌ | ❌ |

**Décisions MEDMEDBEN du 2026-10-08** : admin + vendeur (depuis l'écran Vente), dette sans plafond, solde net
affiché — le vendeur voit donc la dette envers un CONFRÈRE (exception limitée aux confrères à « le vendeur n'a
aucun accès aux fournisseurs ») et crée la fiche fournisseur liée à un nouveau confrère, jamais une autre.
Audit sécurité du 2026-10-08 : l'achat d'un vendeur ne peut pas faire baisser le dernier prix d'achat (il fixe
le plancher de vente, règle 13) → 422 `PRICE_BELOW_COST`. Fournisseur lié désactivé : le client redevient
ordinaire (plafond). Limite connue : sans coût connu, le premier prix saisi fixe le plancher.

## Transferts magasin ↔ dépôt
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Créer une demande (magasin) | ✅ | ✅ | ❌ |
| Accepter / préparer / expédier | ✅ | ❌ | ✅ |
| Réceptionner au magasin | ✅ | ✅ | ❌ |
| Refuser / annuler | ✅ | ⚠️ (sa demande) | ✅ (préparation) |

**Décisions du 2026-09-21 (implémentation de P0 #8)** — le « ⚠️ » est appliqué à la lettre :
- **REFUSER** (`REFUSEE`) est un geste du DÉPÔT : réservé à l'ADMIN et au MAGASINIER.
- **ANNULER** (`ANNULEE`) est un geste du DEMANDEUR : ADMIN, ou le vendeur **auteur** de la demande.
  Un autre vendeur reçoit 403 ; le magasinier n'annule pas, il refuse.
- Les deux ne sont possibles **que tant que rien n'est expédié**. Après l'expédition, la marchandise
  est en transit : le transfert doit être réceptionné (règle 7), l'écart éventuel retourne au dépôt.
- **Lecture** (`GET /transfers`, `GET /transfers/:id`) : ouverte aux TROIS rôles par un guard de
  RÔLE seul, sans permission supplémentaire. Chacun tient un bout du flux et doit voir le même
  tableau ; aucune permission existante n'est commune aux trois, et en inventer une dépasserait
  cette matrice.

## Inventaire / Planning
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lancer un inventaire / comptage | ✅ | ❌ | ✅ |
| Valider un ajustement d'inventaire | ✅ | ❌ | ❌ |
| Entrée de stock manuelle sans achat (`POST /stock/entries`, `stock.adjust`, droits relus ; mouvement `ENTREE_MANUELLE`, motif obligatoire, auteur + audit — décision du 2026-10-13) | ✅ | ❌ | ✅ |
| Modifier un comptage EN COURS | ✅ | ❌ | ✅ |
| Corriger un comptage TERMINÉ non ajusté (reste terminé, date de clôture d'origine) | ✅ | ❌ | ❌ (403 : le compteur ne réécrit pas ses écarts) |
| Supprimer un inventaire EN COURS (`DELETE /inventories/:id`, aucun stock ne bouge, état gardé à l'audit) | ✅ | ❌ | ✅ |
| Supprimer un comptage TERMINÉ non ajusté | ✅ | ❌ | ❌ (403) |
| Supprimer / modifier un inventaire AJUSTÉ | ❌ (409, figé — en refaire un) | ❌ | ❌ |
| Créer un planning hebdomadaire | ✅ | ❌ | ❌ |
| Voir / exécuter ses tâches planifiées | ✅ | ✅ | ✅ |

**Décisions du 2026-09-21 (implémentation de P0 #10)** :
- Chaque membre ne voit et n'exécute **que SES tâches** — le serveur cloisonne, quel que soit le filtre
  envoyé ; une tâche d'autrui répond 404. L'ADMIN voit tout et filtre par membre.
- Démarrer / terminer : le membre **assigné** ou l'ADMIN. Terminer exige un **résultat**.
- Modifier / réassigner : ADMIN, tant que la tâche n'est pas terminée. Supprimer : ADMIN, **tant que personne
  ne l'a commencée**. Une tâche close ne se réécrit plus.
- Audit : seuls les gestes de l'ADMIN y figurent ; le travail courant du membre reste dans la tâche.

## Communication interne (P1 n°17, ajouté le 2026-09-24)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Ouvrir un fil, écrire dedans, le lire | ✅ | ✅ | ✅ |
| Lire ou écrire dans un fil dont je ne suis PAS participant | ❌ | ❌ | ❌ |
| Clore un fil | ✅ (s'il y participe) | ✅ (l'auteur) | ✅ (l'auteur) |
| Lister les membres à qui écrire (id + nom) | ✅ | ✅ | ✅ |

**Aucune permission, garde sur la PARTICIPATION** — même principe que les notifications. Un fil dont je ne
fais pas partie répond **404, pas 403** : un 403 confirmerait son existence, donc son sujet (« Problème caisse
Karim »), ce qui est déjà une fuite.

**Décision à figer : l'admin n'a AUCUN accès de modération** aux fils dont il n'est pas participant, et il
n'existe volontairement aucune route pour s'ajouter à un fil existant — ce serait le seul moyen de contourner
le cloisonnement. Si un besoin de modération apparaît, il faudra le trancher ici AVANT de toucher au code.

L'annuaire des destinataires est une route **dédiée** (`GET /conversations/recipients`, id et nom seulement) :
`/users` reste réservé à l'admin, alors que les trois rôles doivent pouvoir ouvrir un fil.

## Rapports d'activité — ventes / stock / achats (P1 n°21, ajouté le 2026-09-26)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Rapport des ventes (CA, TVA, remises, marge, tendance) | ✅ | ❌ | ❌ |
| Rapport de stock (valeur au coût, par emplacement) | ✅ | ❌ | ❌ |
| Rapport des achats (commandé, reçu, par fournisseur) | ✅ | ❌ | ❌ |

**ADMIN SEUL**, gardé par le rôle et non par une permission. Deux raisons qui vont ensemble : la spec ne liste
« rapports » que dans les accès de l'admin (`docs/spec-fonctionnelle.md` §2), et ces rapports portent le
**chiffre d'affaires** et la **marge** du magasin — exactement ce que le tableau de bord refuse déjà à un vendeur
(il ne lui montre que SES ventes) et au magasinier (aucun CA).

⚠️ **La valeur du stock au coût, elle, N'EST PAS un secret** (audit sécurité du 2026-09-26) : depuis la décision
du 2026-09-22, les trois rôles lisent le coût d'achat (`GET /products`) et les quantités (`GET /stock`) — la
multiplication est à la portée de tous, et le rapport des dormants (n°20) en donne déjà une partie. Le rapport de
stock reste réservé à l'admin par cohérence de l'écran, pas par confidentialité. **À trancher par MEDMEDBEN** :
soit on l'accepte (rien à faire), soit la valeur doit redevenir secrète — et c'est alors `cost.read` des rôles
non-admin qu'il faut revoir, pas ce rapport.

⚠️ **À ne pas confondre avec les rapports PRODUITS (n°20)**, ouverts aux trois rôles : ceux-là ne rendent que
des listes et des quantités. Les deux familles vivent sous le même préfixe `reports/` mais n'ont pas la même
garde — un test e2e vérifie que fermer l'une n'a pas fermé l'autre.

Si MEDMEDBEN veut ouvrir le rapport de STOCK au magasinier, c'est une ligne (voir l'avertissement ci-dessus).

**Exports (tranche B, livrée le 2026-09-26)** : un fichier suit EXACTEMENT la garde de la liste qu'il exporte —
mêmes `@Roles` et `@RequirePermissions` que la route `GET` de la liste, et les lignes passent par le MÊME
`findAll` (donc même cloisonnement : un vendeur n'exporte que SES ventes ; sans `stock.read.warehouse`, le dépôt
n'apparaît pas). Un fichier n'est pas un contournement de permission. Un test e2e compare, pour chaque rôle, le
statut de la liste et celui de l'export, et un test unitaire compare leurs métadonnées de garde. Les exports de
listes relisent en plus les droits EN BASE (`@RequireFreshAccess`) : plus strict que la liste, un admin rétrogradé
n'extrait plus rien.

| Export (`?format=xlsx\|csv\|pdf`) | Garde = celle de | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|---|
| `GET /reports/{sales,stock,purchases}/export` | rapport correspondant | ✅ | ❌ | ❌ |
| `GET /sales/export` | `GET /sales` | ✅ (toutes) | ✅ (les siennes) | ❌ |
| `GET /customers/export` (`debtOnly` = dettes clients) | `GET /customers` | ✅ | ✅ | ✅ |
| `GET /suppliers/export` (`debtOnly` = dettes fournisseurs) | `GET /suppliers` | ✅ | ❌ | ✅ |
| `GET /stock/export`, `GET /stock/movements/export` | `GET /stock`, `GET /stock/movements` | ✅ | ✅ | ✅ |
| `GET /inventories/export` | `GET /inventories` | ✅ | ❌ | ✅ |
| `GET /purchase-orders/export` | `GET /purchase-orders` | ✅ | ❌ | ✅ |
| `GET /receptions/export` | `GET /receptions` | ✅ | ❌ | ✅ |

⚠️ Conséquence à connaître : ce que la LISTE montre, le fichier le montre aussi — par exemple le magasinier lit
déjà les dettes clients dans la liste des clients (écart (1) du n°15, en attente de décision) ; il peut donc
aussi exporter les dettes clients. Fermer l'un sans l'autre serait incohérent : c'est la liste qu'il faudrait
fermer.

Lecture **sensible** (`@RequireFreshAccess`) : un admin rétrogradé cesse de lire CA et marge à la seconde, sans
attendre l'expiration de son jeton.

## Bons PDF et import Excel/CSV (P1 n°21c, ajouté le 2026-09-27)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Bon de commande fournisseur (`GET /purchase-orders/:id/pdf`) | ✅ | ❌ | ✅ |
| Bon de transfert (`GET /transfers/:id/pdf`, sans prix) | ✅ | ✅ | ✅ |
| Importer des produits (`POST /imports/products`) | ✅ (`product.write` + `price.manage`) | ❌ | ❌ |
| Importer des clients (`POST /imports/customers`) | ✅ (`customer.write` + `price.manage` : plafond de crédit) | ❌ | ❌ |
| Importer des fournisseurs (`POST /imports/suppliers`) | ✅ (`supplier.write`) | ❌ | ❌ |

Chaque bon a la garde du DÉTAIL qu'il imprime. L'import est de la **saisie en masse** : ADMIN seul, même là où
le vendeur crée à l'unité (clients). Création seulement ; un doublon est refusé. Le modèle à remplir porte la garde
de son import (prouvé par `export-guards.spec.ts`).

## Paramètres (P1 bis n°21h, ajouté le 2026-09-28)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lire les tarifs actifs (`GET /pricing/tiers`) | ✅ | ✅ (`price.read`) | ✅ (`price.read`) |
| Créer, renommer, désigner par défaut, (dés)activer un tarif | ✅ (`price.manage`) | ❌ | ❌ |
| Lire / modifier l'identité du magasin imprimée (`/settings/store`) | ✅ (`settings.manage`) | ❌ | ❌ |

Un seul tarif par défaut ; le défaut ne se désactive pas. **TVA retirée le 2026-10-05** : `/pricing/tax-rates`
n'existe plus (404). Identité : un champ vide retombe sur la variable
d'environnement `STORE_*` du serveur.

## Étiquettes code-barres (P1 n°21b, ajouté le 2026-09-27)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Imprimer des étiquettes (`POST /products/labels`) | ✅ | ✅ | ✅ |
| Exporter les produits sélectionnés (`POST /products/export`, PDF/Excel/CSV ; prix d'achat seulement avec `cost.read`) | ✅ | ✅ | ✅ |

Garde : les trois rôles + `product.read` **ET** `price.read` (le prix est imprimé). Aucune écriture : une
lecture en POST, parce qu'une liste de 200 produits ne tient pas dans une URL. Produits actifs seulement.

## Contact clients ciblé (P2 n°23, ajouté le 2026-09-29)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Clients à prévenir d'un produit (`GET /products/:id/prospects`) | ✅ (`product.read` + `customer.read`, droits relus) | ❌ | ❌ |

La liste révèle ce que chaque client achète : réservée à l'ADMIN, comme le total acheté d'un client.

## Historique des prix de vente (P1 bis n°21n, ajouté le 2026-09-29)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lire l'historique des tarifs d'un produit (`GET /products/:id/price-history`) | ✅ (avec l'auteur) | ✅ (`price.read`, sans l'auteur) | ✅ (`price.read`, sans l'auteur) |

Lu de l'audit des tarifs (mêmes lecteurs que les prix) ; l'auteur est une donnée d'audit, montré à l'ADMIN seul,
rôle relu en base (`@RequireFreshAccess`).

## Devis (P1 n°21a, ajouté le 2026-09-26)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Créer un devis, le lire, son PDF | ✅ | ✅ | ❌ |
| Envoyer / accepter / refuser | ✅ | ✅ | ❌ |
| Modifier un devis BROUILLON (`PATCH /quotes/:id`, P1 bis n°21m) | ✅ (tous) | ✅ (les siens) | ❌ |
| Convertir en vente (`POST /quotes/:id/convert`) | ✅ | ✅ (caisse, crédit : droits de la vente) | ❌ |
| Remise dans un devis | ✅ | ❌ (reprise à la conversion si l'admin l'a accordée) | ❌ |

Même garde que la vente : ADMIN ou VENDEUR avec `sale.create`, aucune permission nouvelle. La conversion
passe par le cœur de la vente : `sale.credit` pour un reste à crédit, caisse OUVERTE du convertisseur
pour les espèces, plafond de crédit, anti-stock-négatif, plancher du coût d'achat — tous vérifiés au jour
de la vente. Mutation d'argent : dans `MONEY_ROUTES`, clé d'idempotence obligatoire.

⚠️ **À confirmer par MEDMEDBEN — visibilité PARTAGÉE** : tout vendeur voit et convertit les devis de tous
(un client qui revient ne retombe pas toujours sur le même vendeur). C'est l'inverse des ventes, où le
vendeur ne voit que les siennes. Revenir au cloisonnement = une ligne dans `QuotesService`.
Conséquences à connaître : un vendeur peut aussi REFUSER le devis d'un collègue (tracé dans l'Historique avec
son auteur) ; et si un collègue convertit mon devis, la vente est à SON nom — je vois qu'elle existe, mais
`GET /sales/:id` me la refuse (les ventes restent cloisonnées).

## Rapports produits (P1 n°20, ajouté le 2026-09-26)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lire les produits dormants (et la valeur immobilisée) | ✅ | ✅ | ✅ |
| Lire les plus vendus / plus demandés / non servis, en QUANTITÉS | ✅ | ✅ | ✅ |
| Voir le CHIFFRE D'AFFAIRES par produit | ✅ | ❌ | ❌ |

**Ouvert aux trois rôles, contrairement au réapprovisionnement (n°19)** : cette liste ne porte NI fournisseur NI
chemin vers une commande. Chacun en fait quelque chose — l'admin achète, le magasinier transfère, le vendeur
pousse ce qui dort (« promotion », spec §20).

⚠️ **Le chiffre d'affaires est RÉSERVÉ à l'ADMIN**, et c'est une fuite qui a été rattrapée avant commit. Le
tableau de bord (n°15) ne montre à un vendeur que **SES** ventes, et ne montre aucun CA au magasinier (il n'a
pas `sale.create`). Rendre ici le CA global par produit à tout porteur de `product.read` contournait ces deux
cloisonnements d'un coup — le top 10 sommé approche même le CA du magasin. Les **quantités** restent visibles :
« ce qui part » est une information de rayon. Un montant interdit vaut `null`, **jamais zéro** (un zéro se
lirait « rien vendu »).

> La décision du 2026-09-22 ouvre le **coût d'achat** aux trois rôles, pas le chiffre d'affaires. Les deux ne
> se confondent pas : le coût est le plancher de vente dont le vendeur a besoin, le CA est un résultat.

Les permissions du rapport dormant sont **cumulatives** : `product.read` **ET** `cost.read` (il rend une valeur
de stock au coût, comme la fiche produit) **ET** les deux `stock.read.*` (le chiffre couvre le magasin **et** le
dépôt, même exigence que le tableau de bord). Les trois rôles les portent aujourd'hui ; ces permissions
existent pour pouvoir être **retirées**, et ce rapport ne doit pas devenir le contournement du jour où elles le
seront. Éprouvé pour de bon : un test e2e retire `cost.read` du rôle VENDEUR et attend un **403**.

Lecture **sensible** (`@RequireFreshAccess`) : les droits sont relus en base, donc un compte rétrogradé cesse
aussitôt de lire coûts et CA au lieu d'attendre l'expiration de son jeton.

## Réapprovisionnement (P1 n°19, ajouté le 2026-09-25)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lire la liste « à racheter » | ✅ | ❌ | ✅ |
| Recevoir les alertes STOCK_FAIBLE / RUPTURE | ✅ | ❌ | ✅ |
| Commander (depuis la liste ou ailleurs) | ✅ | ❌ | ✅ |
| Régler le seuil minimum d'un produit (fiche produit, `product.write` depuis le 2026-10-11) | ✅ | ❌ | ✅ |

**Gardé par `purchase.create`, pas par le rôle seul** : ceux qui peuvent AGIR. Le vendeur est exclu pour deux
raisons qui vont ensemble — il ne peut pas passer de commande, et la liste porte le **fournisseur principal** et
le **dernier prix d'achat** de chaque produit, alors que la matrice lui ferme les fournisseurs (`supplier.read`).
Lui montrer cette liste serait lui montrer une porte fermée, avec les prix d'achat par-dessus.

> Le coût d'achat est visible des trois rôles (décision du 2026-09-22) — mais **sur la fiche produit et en
> vente**, là où il sert de plancher au vendeur. Ce n'est pas un droit d'accès à la liste d'achats à faire.

Lecture **sensible** (`@RequireFreshAccess`) : les droits sont relus en base, pas pris dans le token. Sans cela
un compte rétrogradé continuerait de lire coûts et fournisseurs pendant les 15 minutes de son access token.

**Les alertes ne partent qu'au FRANCHISSEMENT du seuil**, jamais à chaque mouvement, et jamais à l'auteur du
mouvement. Sans cette garde, chaque vente d'un produit déjà sous son seuil réécrit la même alerte et enterre les
autres — contre-épreuve faite : garde retirée, trois alertes identiques au lieu d'une.

Le contenu de l'alerte (nom du produit, quantité restante, seuil) respecte la règle gravée aux notifications :
**rien qu'un magasinier ne pourrait lire à l'écran**. Aucun prix, aucun fournisseur dans le message — une
notification survit à un changement de rôle et n'est jamais re-filtrée à la lecture.

## Signalements (P1 n°18, ajouté le 2026-09-25)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Signaler un problème | ✅ | ✅ | ✅ |
| Lire les signalements de toute l'équipe | ✅ | ✅ | ✅ |
| « Je m'en occupe » / marquer résolu | ✅ | ✅ (si libre ou confié à lui) | ✅ (idem) |
| Joindre une photo | ✅ | ✅ (sur SON signalement) | ✅ (sur SON signalement) |
| Confier le signalement à un membre | ✅ | ❌ | ❌ |
| Fermer un signalement | ✅ | ❌ | ❌ |
| Modifier un signalement clos | ❌ | ❌ | ❌ |

**Décision figée : PAS de cloisonnement — un signalement est visible de toute l'équipe.** C'est l'inverse des
notifications et des fils de discussion, et c'est voulu : un signalement est de l'information **opérationnelle**
(un stock faux, une étagère abîmée, un poste en panne), ni argent ni donnée personnelle. Le cacher à celui qui
va vendre l'article annule l'intérêt de l'avoir signalé. Ce qui est gardé, ce sont les **décisions** : attribuer
et fermer restent à l'admin.

**Signaler n'exige aucune permission**, volontairement : celui qui voit le problème est rarement celui qui a le
droit de le corriger, et un signalement qu'on ne peut pas déposer ne remonte jamais. Le débit est bridé
(20/min) parce que chaque signalement notifie **tous** les admins.

**Un signalement ne touche JAMAIS au stock** — « stock faux » se corrige par un inventaire ou un ajustement
tracé, jamais par l'écran de signalement. Éprouvé par un test e2e dédié.

La photo ne sort que par une route **authentifiée** (`GET /problems/:id/photo`) : le stockage serveur est privé,
il n'existe aucune URL publique. Taille bornée à 2 Mo **avant** lecture complète du corps, type vérifié sur les
OCTETS et non sur le nom du fichier.

## Notifications (P1 n°16, ajouté le 2026-09-23)
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Lire SES notifications | ✅ | ✅ | ✅ |
| Marquer SES notifications comme lues | ✅ | ✅ | ✅ |
| Lire ou modifier celles d'un autre | ❌ | ❌ | ❌ |

**Aucune permission n'est exigée, et c'est volontaire** : un droit que les trois rôles portent est un droit
mort. Ce qui est gardé ici, c'est le **destinataire** — `userId` vient toujours du token, jamais d'un
paramètre, et l'admin n'a aucun chemin privilégié vers la boîte d'un collègue (cloisonnement plus fort qu'un
droit de route). La lecture est **sensible** (`@RequireFreshAccess`) : un compte désactivé ou rétrogradé cesse
aussitôt de lire sa boîte.

**Règle à graver** : ne jamais mettre dans le titre ou le corps d'une notification ce que le rôle destinataire
ne pourrait pas lire à l'écran. Une notification survit à un changement de rôle et n'est jamais re-filtrée à
la lecture — c'est pourquoi le montant d'une réception a été retiré du message ; le lien ramène au document,
où le serveur reste juge.

## Administration
| Action | Admin | Vendeur/Caissier | Magasinier |
|---|---|---|---|
| Gérer utilisateurs / rôles / permissions | ✅ | ❌ | ❌ |
| Supprimer un compte (`DELETE /users/:id` : ARCHIVÉ — inactif, sans rôle, sessions coupées, email/téléphone libérés, hors liste ; l'historique le garde nommé ; jamais soi-même ni le dernier admin actif ; irréversible) | ✅ | ❌ | ❌ |
| Modifier les paramètres système | ✅ | ❌ | ❌ |
| Consulter l'audit / traçabilité | ✅ | ❌ | ❌ |

**Décision du 2026-09-21 (implémentation de P0 #11)** : la lecture du journal est relue EN BASE à chaque
appel (`@RequireFreshAccess()`), comme la lecture des comptes : un admin rétrogradé perd l'accès
immédiatement. Aucune route n'écrit, ne modifie ni n'efface une entrée du journal.

## Décision du 2026-09-14 (MEDMEDBEN) — perte / casse du magasinier
- Le « ⚠️ » de la matrice est appliqué à la lettre : une perte déclarée par le **MAGASINIER** crée une
  `StockLossDeclaration` **EN_ATTENTE** ; le stock ne bouge qu'à la **validation de l'ADMIN**
  (`stock.adjust.validate`). Refusée : aucun mouvement, la déclaration reste en historique.
- L'ADMIN qui déclare applique directement. Même règle hors-ligne (handler de sync `MANUAL`).
- Les droits qui décident « appliquer / valider » sont relus EN BASE (`FreshAccessGuard` sur les routes de
  pertes ET sur `POST /sync`) : un admin rétrogradé perd la main tout de suite.
- Le VENDEUR voit dans le journal les mouvements `PERTE_CASSE` (le stock doit rester explicable), mais
  **ni le constat, ni le déclarant** (`comment`, `userId`, `operationId` masqués sans `stock.loss`).

## Décision du 2026-09-14 (MEDMEDBEN) — coût d'achat · **amendée le 2026-09-22**
- ~~Le coût d'achat est visible par l'ADMIN et le MAGASINIER, jamais par le vendeur.~~ **Depuis le 2026-09-22
  (MEDMEDBEN)**, le **VENDEUR a `cost.read`** : le coût d'achat (`Product.lastPurchasePriceHt`) est le plancher du
  prix qu'il peut modifier en vente, il doit le connaître — hors ligne compris. Raison : garder le coût secret
  tout en l'utilisant comme plancher le laissait deviner (un refus sous le coût, un accord au-dessus) ; le rendre
  visible est honnête et permet de baisser jusqu'à lui.
- Le serveur continue de renvoyer `null` à qui n'a pas `cost.read` (aucun rôle aujourd'hui).
- `mainSupplierId` reste masqué sans `supplier.read` (le vendeur n'a aucun accès fournisseurs) et n'est **jamais**
  enregistré en local. Le **coût, lui, est enregistré** dans la base locale : les trois rôles le voient, le poste
  partagé ne révèle donc rien à personne.

## Décisions figées (2026-09-09)
- **Tarifs : gérés par l'admin.** Le vendeur applique les tarifs, et peut **modifier le prix d'une ligne au moment de la vente** (décision MEDMEDBEN 2026-09-22) — jamais sous le dernier prix d'achat, sans coût connu jamais sous le plus bas de ses tarifs ; tracé. Pas de remise libre (`sale.discount` = admin).
- **Vente à crédit** : autorisée au vendeur, dans la **limite de crédit du client** définie par l'admin.
- **Commandes fournisseurs** : créées/modifiées par l'**admin ET le magasinier**. Confirmation/annulation = admin.
- **Plafond de crédit par défaut = 0** pour tout nouveau client (aucun crédit sans décision explicite de l'admin).
- **Le magasinier ne peut PAS confirmer une commande** — il la crée et la modifie, la confirmation reste à l'admin.
- **Le vendeur n'a AUCUN accès aux fournisseurs** (ni lecture ni écriture). La ligne « Gérer fournisseurs »
  était ambiguë entre lecture et gestion : elle est scindée ci-dessus. `supplier.read` est accordé à
  l'admin et au magasinier uniquement.

## Implémentation (2026-09-09)

Cette matrice est appliquée par deux guards globaux, dans cet ordre :
`JwtAccessGuard` (authentifie, pose `req.user`) puis `RolesGuard` (autorise).

**Garde-fou** : une route authentifiée **sans `@Roles(...)` explicite est refusée** (`FORBIDDEN_ROLE`).
Oublier le décorateur ferme la route au lieu de l'ouvrir — conformément à la règle 1 de `CLAUDE.md`.
Les permissions atomiques (`@RequirePermissions(...)`) sont exigées **en plus** du rôle, toutes.

**Gestion des comptes — garde-fous (2026-09-11, suite aux audits de la feature P0 #1)** :
- `FreshAccessGuard` sur `/users` : l'accès (actif + rôles) est relu **en base** à
  chaque appel ; un admin désactivé ou rétrogradé perd la main tout de suite, sans attendre
  l'expiration de son access token (15 min).
- Un admin ne modifie **ni ses propres rôles, ni sa propre activation**
  (`SELF_MODIFICATION_FORBIDDEN`) : ces changements passent par un autre administrateur.
- Le système garde toujours **au moins un admin actif** (`LAST_ACTIVE_ADMIN`), contrôle fait sous
  verrou dans la transaction (deux admins qui se retirent mutuellement : il en reste un).
- L'UI dérive ses menus des mêmes règles (`app/lib/ui/navigation.dart`), sans jamais s'y substituer.

## Argent de l'admin — décision MEDMEDBEN du 2026-12-19

Seul l'ADMIN voit le chiffre d'affaires, les marges et l'argent du magasin. Appliqué serveur (réponses
API) ET app :
- Vendeur : ventes et retours **du jour seulement** (`GET /sales`, export, `GET /sales/returns`), sans
  profit ni marge ; accueil = ses ventes du jour, sans courbe 30 jours ; pas d'« Historique des achats »
  d'un client.
- Vendeur et magasinier : plus de total des dettes clients / fournisseurs à l'accueil ; rapport des
  produits dormants sans la valeur immobilisée (`sleepingValueHt` = `null`) ; pas de marge sur la fiche
  produit en Vente.
- Inchangé : le coût d'achat (`cost.read`, décision du 2026-09-22), le solde d'un client (vente à
  crédit), la caisse ouverte et le rapport Z pour le vendeur qui tient la caisse.

## Main libre sur ventes et retours — décision MEDMEDBEN du 2026-12-19

Qui vend (admin, vendeur) corrige librement : modifier un bon à toute date (le baisser compris), corriger
l'argent versé (jusqu'à 0, même avec des retours), faire un retour avec ou sans bon, annuler un retour. Le
vendeur sur SES ventes, l'admin sur toutes. Annuler ou supprimer un bon entier reste à l'admin. Chaque
correction passe par des opérations inverses tracées (stock, caisse ouverte, dette), jamais par un écrasement.
