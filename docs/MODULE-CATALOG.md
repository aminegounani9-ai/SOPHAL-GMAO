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
