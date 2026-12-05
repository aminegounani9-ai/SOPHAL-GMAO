# SOPHAL GMAO — Catalogue des modules

**Révision :** 4 décembre 2026  
**Application :** SOPHAL GMAO · Engineering + Gestion de stock  
**Règle de données :** aucune donnée opérationnelle fictive n'est créée.

## 1. Engineering & maintenance

| Module | Contenu fonctionnel |
|---|---|
| Vue générale Engineering | Parc machines, pannes ouvertes, PM, MTBF, MTTR, disponibilité et effectif actif |
| Équipements & QR | Fiche équipement commune, identifiant UUID, QR direct, scan mobile, fiche technique et historique |
| Effectif | Matricule, identité, fonction, service, rôle, contrat et affectations par unité |
| Pannes & ordres de travail | Déclaration, diagnostic, équipement, dates, technicien, arrêt, statut et pièces associées |
| Historique des pannes | Recherche, filtres, consultation et suivi des WO |
| Maintenance préventive | Planification, fréquence, tolérance, responsable, report et réalisation |
| Operating Time | Heures planifiées, marche, arrêt et commentaire |
| Pièces Engineering | Références techniques et compatibilité machine/pièce |
| Demandes magasin Engineering | Demande de pièces reliée à la panne/WO et suivi de liaison avec le magasin |
| SOP | Références, versions, équipement/unité, dates d'application/révision et validateur |
| Statistiques & fiabilité | Indicateurs de fiabilité et disponibilité |
| Référentiels Engineering | Listes de référence et paramètres |

## 2. Magasin & stock

| Module | Contenu fonctionnel |
|---|---|
| Pièces de rechange | Catalogue technique, références OEM, caractéristiques, compatibilités, seuils et stock |
| Catégories | Classification et familles des pièces |
| Demandes de pièces | Demande, validation, réservation et délivrance |
| Mouvements de stock | Entrées, sorties, ajustements, recherche et export CSV |
| Entrepôts | Création, modification, site, services/unités rattachés et accès utilisateurs |
| Emplacements | Zones, allées, racks, étagères, bacs et hiérarchie de stockage |
| Cartographie des magasins | Visualisation des entrepôts et emplacements |
| Assistant magasin mobile | Scan QR/code-barres et opérations terrain |
| Transferts | Transferts entre entrepôts/emplacements et suivi des lignes |
| Inventaires | Comptage, écarts, validation et historique |
| Rapports & analyses | Indicateurs, niveaux de stock et mouvements |

## 3. Pilotage & administration

| Module | Contenu fonctionnel |
|---|---|
| Gestion des projets | Portefeuille, projets, tâches, calendrier et Gantt |
| Suite de pilotage projet | Jalons, risques, problèmes/actions, réunions, documents, demandes de changement, RACI, commentaires, dépendances et équipe des tâches |
| Utilisateurs & rôles | Membres, rôles, permissions par module et affectations de périmètre |
| Organisation | Directions/managements, sites, services, unités et départements |
| Centre de contrôle | Supervision, alertes et état de la plateforme |
| Paramètres | Société, identité visuelle, couleurs, logo, coordonnées et notifications |
| Owner Control Center | Fonctions de contrôle réservées au propriétaire de la plateforme |

## 4. Données réelles vérifiées dans SOPHAL GMAO

Snapshot de lecture seule réalisé le 4 décembre 2026 :

| Données | Enregistrements |
|---|---:|
| Équipements | 446 |
| Pannes | 999 |
| PM programmées | 1 356 |
| PM réalisées | 1 331 |
| Operating Time | 2 598 |
| Personnel Engineering | 140 |
| Articles/produits techniques | 42 |
| Détails de pièces | 41 |
| Entrepôts | 2 |
| Mouvements de stock | 15 |
| Demandes magasin | 11 |
| Projets | 3 |
| Historique d’activité projet | 58 |
| Tâches de projet | 5 |

## 5. Modules prêts à l'emploi mais sans historique source

Les tables suivantes ne contiennent pas encore d'enregistrements dans le périmètre SOPHAL SPA vérifié :

- SOP : 0. La source Engineering vérifiée contient également 0 SOP.
- Inventaires : 0. La source Gestion Stock vérifiée contient également 0 inventaire.
- Transferts : 0. La source Gestion Stock vérifiée contient également 0 transfert.
- Réservations : 0. La source Gestion Stock vérifiée contient également 0 réservation.
- Jalons, risques, problèmes, réunions, documents, RACI et demandes de changement projet : 0 dans la cible.

Les écrans, formulaires et workflows correspondants sont disponibles pour enregistrer les opérations réelles. **Ne pas remplir ces tables avec des exemples présentés comme des opérations SOPHAL.**

## 6. Périmètre conservé

- Le module Équipements est présenté une seule fois dans la navigation unifiée. Engineering et Magasin utilisent le même référentiel org_equipment.
- Le module Articles reste absent de la navigation utilisateur ; la table products reste conservée car elle sert au catalogue de pièces et aux relations de stock.
- Les modules commerciaux retirés du périmètre actif ne sont pas réactivés automatiquement : Achats, Ventes, Dépenses, Paiements, Clients, Retours, Lots/Péremption et Fournisseurs.
- Aucune table ni aucun enregistrement n'a été supprimé dans le cadre de cette révision.
- Aucun transfert ou synchronisation de données des projets sources n'est effectué par ce catalogue.


## 7. Audit croisé des bases sources — 5 décembre 2026

Périmètre retenu : uniquement la société **Sophal SPA** dans la base Gestion Stock Pro. Les sociétés de démonstration et les autres tenants de la base source ne sont pas importés.

- Engineering source : 443 tags machines présents dans le référentiel unifié ; aucun tag machine source manquant. Les volumes des pannes (999), PM programmées (1 356), PM réalisées (1 331), Operating Time (2 598), effectif (140), affectations (241), pièces Engineering (4), compatibilités machine/pièce (5) et liens panne/pièce (1) correspondent aux volumes du référentiel cible.
- Équipements : 446 équipements dans la cible, dont 3 enregistrements supplémentaires propres à la base unifiée ; aucun équipement source manquant.
- Gestion Stock Pro — tenant Sophal SPA : 2 entrepôts, 5 catégories, 42 produits, 15 mouvements, 2 emplacements, 41 détails de pièces, 76 compatibilités, 11 demandes et 11 lignes de demandes, 3 projets et 5 tâches. Les volumes correspondent à la cible.
- Historique d’activité projet : 58 événements historiques importés avec leurs identifiants, dates, projets et tâches d’origine ; vérification cible = 58.
- Les tables supprimées du périmètre utilisateur ne sont pas réimportées : achats, ventes, dépenses, paiements, clients, retours, lots/péremption et fournisseurs.
- Les identités Auth, invitations, notifications, abonnements push et permissions personnelles ne sont pas copiés automatiquement entre deux projets Supabase distincts : leurs UUID d’utilisateur ne correspondent pas à des comptes Auth présents dans la cible. Les accès doivent être réattribués dans SOPHAL GMAO, sans recopier des mots de passe ou des identifiants d’une autre base.
- Les tables opérationnelles sans historique source (SOP, inventaires, transferts, réservations et sous-modules projet) restent sans données fictives.


### Complément — utilisateurs et habilitations

- 17 appartenances historiques ont été reprises, mais leurs utilisateurs sources n'existent pas encore dans Auth de la cible. Elles sont donc désactivées dans SOPHAL GMAO jusqu'à l'invitation et la création de comptes cibles ; le compte propriétaire déjà présent dans la cible reste le seul membre actif.
- 210 autorisations de modules ont été conservées pour les 15 modules actifs. Elles sont associées aux UUID historiques des utilisateurs sources et ne deviennent effectives qu'après réassociation aux comptes Auth cibles.
- 66 affectations de périmètre et 12 accès entrepôt ont également été conservés avec leurs UUID historiques. Un accès entrepôt du propriétaire a été relié au compte propriétaire cible.
- Les 42 autorisations associées aux clés de modules retirés (Lots, Articles/Products et Fournisseurs) ont été volontairement exclues.
- Un périmètre appartenant à un membre inactif n'a pas été importé.
- La comparaison Auth entre les deux projets a identifié un seul utilisateur commun par email, avec des UUID différents. Aucun mot de passe ni secret Auth n'a été copié ; les autres utilisateurs devront être invités dans la cible puis leurs autorisations réassociées.


## Security and workflow hardening — 2026-12-05

- Removed the public employee-name autocomplete from the unified login screen. The legacy `employee-suggest` Edge Function now requires a JWT and returns no directory data.
- Added a service-role-only, hashed-key login rate limiter: 10 attempts per 15-minute window for both the account key and IP/account key. The limiter stores hashes, not usernames or raw IP addresses. The employee login Edge Function fails closed if the limiter is unavailable.
- Hardened `complete_engineering_pm`: requires an active company membership and an allowed maintenance role; shift leaders and technicians must have edit scope on the equipment, unit, service, department, or site; validates start/end timestamps; locks the planned PM row; and rejects a second completion. Existing historical duplicate PM data is retained unchanged.
- Added `create_engineering_spare_part_request`, a single transaction that validates the WO/company/equipment reference, invokes the existing stock-request authorization workflow, and inserts the Engineering WO link. A failure rolls back both the request and link.
- Updated Engineering UI to call the atomic RPC instead of performing a separate insert.
- No operational records or previously removed modules were deleted or restored.

## 8. Relations inter-modules

Le schéma détaillé des relations, des clés partagées, du workflow Engineering → Magasin et des contrôles d'intégrité est documenté dans [`MODULE-INTEGRATION-MAP.md`](./MODULE-INTEGRATION-MAP.md). Les contrôles SQL de ce document sont en lecture seule ; aucune donnée opérationnelle n'a été modifiée.
