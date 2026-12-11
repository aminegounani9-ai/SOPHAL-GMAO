# SOPHAL GMAO V2 — Rapport d'audit initial

**Date :** 10 décembre 2026  
**Périmètre :** dépôt GitHub `SOPHAL-GMAO`, branche `main`, Supabase de production, Cloudflare Pages `sophal-gmao`.  
**Statut :** audit du noyau et sécurisation initiale réalisés ; Phase 1 non clôturée tant que l'audit détaillé de chaque interface et la restauration d'une sauvegarde complète ne sont pas validés.

## 1. Architecture constatée

- Frontend React + TypeScript + Vite.
- Backend PostgreSQL, Supabase Auth, fonctions Edge et politiques RLS.
- Déploiement Cloudflare Pages, branche de production `main`, sortie `dist`.
- L'application est déjà fonctionnelle sur plusieurs domaines, mais certains fichiers centraux restent volumineux et monolithiques (`App.tsx`, `EngineeringApp.tsx`, `UserManagement.tsx`). Aucune migration de framework n'est justifiée à ce stade.

## 2. Inventaire de la base

Après les migrations V2 initiales :

- **74 tables publiques**, toutes avec RLS activé.
- **230 policies RLS**.
- **113 migrations** enregistrées.
- **3 tables RLS sans policy client**, réservées aux accès de service : alias de connexion, nonces de synchronisation équipement et snapshots de contrôle de comptes.
- Aucun bucket ni objet Supabase Storage n'est présent actuellement.

### Données métier observées

| Domaine | Volume |
|---|---:|
| Équipements | 446 |
| Pannes / enregistrements WO | 1 002 |
| PM programmées | 1 356 |
| PM réalisées | 1 331 |
| Temps de fonctionnement | 2 598 |
| Personnel | 140 |
| Articles magasin | 42 |
| Mouvements de stock | 24 |
| Demandes magasin | 14 |
| Projets | 3 |
| Tâches projet | 5 |

Les données sont réelles ; aucun chiffre de démonstration n'a été ajouté.

## 3. Utilisateurs, personnel et affectations

- 107 comptes Auth.
- 124 lignes d'appartenance entreprise : 2 actives et 122 inactives.
- 17 lignes d'appartenance ne correspondent pas actuellement à un compte Auth.
- 124 affectations de rôle, dont 17 sans compte Auth correspondant.
- 289 permissions de module, dont 210 sans compte Auth correspondant.
- 182 affectations de périmètre, dont 11 sans compte Auth correspondant.
- 140 fiches personnel, dont 106 reliées à un compte.
- 254 anciennes affectations personnel/unité.
- 34 mappings historiques de périmètre ; 58 anciennes affectations ne sont pas couvertes par le mapping actuel.

**Décision de conservation :** ces lignes non reliées sont traitées comme des données en attente de réconciliation, pas comme des déchets. Aucune affectation, aucun utilisateur, aucun rôle ni aucune permission n'a été supprimé ou réinitialisé.

## 4. Intégrité des données de maintenance

- Aucun WO sans numéro ni équipement n'a été détecté dans le contrôle effectué.
- Aucun numéro WO dupliqué n'a été détecté.
- Aucune PM sans date planifiée ni machine_tag n'a été détectée.
- Une PM réalisée possède deux enregistrements historiques identiques liés au même plan. Ce doublon historique est conservé ; aucune suppression n'a été faite.
- Trois PM planifiées et trois PM réalisées n'ont pas de `equipment_id`, même si le repère machine est renseigné. Une réconciliation par repère équipement doit être validée avant toute mise à jour.
- Les statuts de panne mélangent notamment `Close` et `Clos`. Le code normalise plusieurs variantes, mais les valeurs historiques devront être harmonisées par migration contrôlée.

## 5. Modules et données encore absents ou incomplets

L'inventaire du schéma et des écrans montre des bases existantes, mais pas encore une couverture Enterprise complète :

- Le suivi des compétences possède des tables, mais le catalogue, les évaluations et les dossiers de développement sont vides.
- La bibliothèque SOP existe dans le schéma, mais ne contient aucun document ; Storage ne contient aucun fichier.
- Le flux WO repose principalement sur la table historique des pannes ; le cycle avancé et son journal de transitions restent à construire.
- Le calendrier PM avancé, les checklists obligatoires, le Gantt maintenance et l'optimisation des ressources doivent être approfondis.
- Les demandes magasin existent, mais les achats, fournisseurs et bons de commande ne forment pas encore un cycle complet.
- Les domaines CAPA/audits, coûts de maintenance et demandes d'intervention DA ne disposent pas encore d'une couverture métier complète dans le schéma actuel.
- Le dashboard global présente des indicateurs réels, mais ne regroupe pas encore tous les KPI demandés. Les calculs de fiabilité existent dans le domaine Engineering et doivent être réconciliés avec le dashboard global.

## 6. Sécurité et corrections appliquées

### Corrections réalisées

1. Suppression de l'autocomplétion publique des noms d'employés dans l'écran de connexion.
2. Endpoint `employee-suggest` remplacé par une réponse 410, JWT obligatoire ; le flux de connexion direct reste disponible.
3. Accès Owner dans le frontend basé sur l'appartenance active et le rôle `owner`, sans UUID codé en dur.
4. Policies des journaux et du centre d'administration basées sur le contrôle Owner dynamique.
5. Protection SQL des lignes Owner et de leurs affectations de rôle : modification, désactivation et suppression bloquées.
6. Centre Owner : fonction `owner-user-admin` déployée avec JWT et vérification du rôle côté serveur. Les actions de désactivation/réactivation conservent un snapshot des appartenances actives et journalisent l'action ; la suppression définitive de comptes est bloquée.
7. RPC `owner_platform_metrics` conservé en façade publique SECURITY INVOKER ; son implémentation privilégiée est dans le schéma privé.
8. Les 18 RPC SECURITY DEFINER destinés aux utilisateurs authentifiés ont été déplacés dans le schéma privé ; les noms RPC publics sont conservés via des wrappers SECURITY INVOKER. Les quatre autres fonctions SECURITY DEFINER publiques restantes sont réservées au rôle service_role.

### Résultat des contrôles

- Le contrôle SQL reconnaît le propriétaire actif et rejette un utilisateur non Owner.
- Les tests de garde empêchent la modification et la suppression de l'appartenance Owner.
- L'Advisor Supabase ne remonte plus de fonction SECURITY DEFINER publique exécutable par les utilisateurs ; l'avertissement restant est **Leaked Password Protection Disabled**.
- L'Advisor Performance ne remonte actuellement aucun problème de niveau warning.
- La protection contre les mots de passe compromis doit être activée dans Supabase Auth > Password Security ; le connecteur utilisé ne propose pas de commande de modification de ce paramètre.

## 7. Sauvegarde

Un snapshot SQL privé a été créé et vérifié avant toute restructuration des affectations :

- **20 tables organisationnelles et d'accès sauvegardées**.
- **1 361 lignes copiées et comptabilisées**.
- Les tables incluent les comptes d'entreprise, rôles, permissions, périmètres, personnel, liens personnel/compte, anciennes affectations, mappings et structures organisationnelles.

Ce snapshot est une sauvegarde ciblée du périmètre organisationnel ; il ne remplace pas une sauvegarde complète point-in-time Supabase ni un test de restauration complet. Aucun nettoyage destructif ne sera autorisé avant cette validation. Aucun fichier Storage n'est à sauvegarder actuellement, car les buckets et objets sont absents.

## 8. Tests et déploiement

- GitHub Actions : vérification TypeScript et build exécutés sur les commits de correction ; le run du dernier commit est encore en cours au moment de ce rapport.
- Cloudflare Pages : le build de production du commit contenant les corrections frontend Owner/login a réussi.
- L'URL de production configurée reste `https://sophal-gmao.pages.dev`, branche `main`.
- Aucun test unitaire, test d'intégration ou test E2E automatisé n'est encore défini dans les scripts du dépôt.
- La validation réelle de l'écran Owner avec une session utilisateur n'a pas été effectuée ici ; les contrôles SQL et le déploiement de la fonction ont été vérifiés sans modifier de compte réel.

## 9. Fichiers et migrations V2 ajoutés ou modifiés

### Frontend / Edge Functions

- `integrations/stock-pro/src/App.tsx`
- `integrations/stock-pro/src/OwnerControlCenter.tsx`
- `supabase/functions/employee-suggest/index.ts`
- `supabase/functions/owner-user-admin/index.ts`
- `supabase/config.toml`

### Migrations

- `20261210195000_sophal_v2_assignment_snapshot.sql`
- `20261210195500_owner_control_center_dynamic_guardrails.sql`
- `20261210200500_move_owner_metrics_to_private.sql`
- `20261210202000_owner_account_control_snapshots.sql`
- `20261210203500_move_authenticated_definers_to_private.sql`

## 10. Travaux restants avant clôture de la Phase 1

1. Terminer l'audit écran par écran et tester chaque module.
2. Obtenir/valider une sauvegarde complète Supabase et effectuer un test de restauration.
3. Activer la protection des mots de passe compromis dans Supabase Auth.
4. Réconcilier les 58 anciennes affectations non mappées et les comptes/permissions/périmètres en attente, sans suppression automatique.
5. Vérifier les trois liens PM sans equipment_id et documenter le doublon historique conservé.
6. Finaliser les tests d'accès Owner/Admin/technicien et les tests de non-régression sur les workflows métier.

**Règle de migration maintenue :** aucun compte, UUID Auth, email, mot de passe, historique WO/PM, équipement ou stock n'a été supprimé ou réinitialisé pendant cette phase.


## 11. Avancement — Calendrier PM et traçabilité (10 décembre 2026)

### Réalisation ajoutée

- Nouveau composant `src/EngineeringPmCalendar.tsx` intégré au module Maintenance préventive.
- Vues disponibles : jour, semaine, mois, trimestre, année et liste.
- Filtres disponibles : unité, équipement, responsable/technicien renseigné sur la PM, service et statut calculé.
- Affichage de la date prévue, de la fenêtre de tolérance, du statut calculé et du rappel J-2.
- Accès direct au formulaire de modification d'une PM depuis le calendrier, selon les permissions déjà fournies par le module.
- Interface traduite en français, anglais et arabe ; direction RTL appliquée à la vue arabe.
- Styles responsives ajoutés dans `src/engineering.css`.

### Règle de tolérance

Le suivi calculé prend désormais en compte la fenêtre symétrique autour de la date prévue : date prévue ± tolérance enregistrée. Les valeurs déjà enregistrées restent la source de vérité. Les valeurs initiales du formulaire restent 7 jours pour mensuel/trimestriel et 15 jours pour semestriel ; aucune tolérance historique n'a été réécrite.

Le rappel J-2 est calculé deux jours avant la fin de la fenêtre. Les statuts enregistrés et les historiques d'exécution ne sont pas modifiés par le calcul.

### Traçabilité backend

Migration ajoutée et appliquée : `20261210210000_engineering_pm_schedule_audit.sql`.

- Nouvelle table `public.engineering_pm_schedule_history`.
- Historique des changements de date, tolérance, statut, responsable et service.
- Une justification est exigée au niveau base de données pour chaque modification de date ou de tolérance.
- Le trigger écrit les anciennes et nouvelles valeurs, l'utilisateur et l'horodatage.
- RLS activée ; lecture limitée à la permission `engPm.view` et au périmètre équipement.
- Les rôles anon et authenticated ne peuvent pas insérer, modifier ou supprimer directement les lignes d'historique ; seule la lecture authentifiée filtrée est accordée.
- Fonction de trigger privée, non exécutable directement par les rôles client.

### Contrôles réalisés

- Test transactionnel : une modification sans justification est rejetée.
- Test transactionnel : une modification avec justification produit une ligne d'historique ; la transaction de test est ensuite annulée. Aucune PM réelle n'a été modifiée.
- Contrôle d'accès SQL : RLS activée, une policy SELECT, aucun SELECT anon, aucun INSERT authenticated, aucun EXECUTE direct de la fonction trigger par authenticated.
- État initial de la table d'historique : 0 ligne.
- Inventaire PM au contrôle : 1 356 planifications ; 1 331 marquées réalisées ; 12 hors tolérance ; 12 dans la fenêtre ; 1 à venir avant la fenêtre. Les statuts sont calculés à partir des dates et tolérances existantes.

### Limites qui restent à traiter

- La table PM actuelle ne possède pas d'identifiant de technicien affecté ni d'identifiant d'équipe ; le filtre utilise donc le champ texte `responsable` et le champ `service_intervenant`. Ne pas présenter ces champs comme une affectation RH validée.
- La détection de conflits horaires réelle nécessite des heures planifiées, durées, indisponibilités et compétences reliées aux personnes ; ces données ne sont pas encore présentes sur les enregistrements PM.
- La vue Gantt, les propositions automatiques de créneaux, la charge des ressources et la logique de campagne U3/1 restent à développer.
- La validation E2E en session authentifiée et sur téléphone reste nécessaire avant de clôturer cette sous-phase.

### Fichiers et objets concernés

- `src/EngineeringPmCalendar.tsx` — nouveau composant.
- `src/EngineeringApp.tsx` — intégration calendrier, fenêtre de tolérance symétrique, justification obligatoire.
- `src/engineering.css` — styles desktop/mobile/RTL, vues trimestre et année.
- `supabase/migrations/20261210210000_engineering_pm_schedule_audit.sql` — table, RLS, index et trigger d'audit.

**État :** calendrier et journal backend implémentés ; tests SQL réussis ; build de prévisualisation réussi. Sous-phase non déclarée terminée avant la confirmation du build de production et les tests réels d'interface.


## 12. Planning des ressources PM — première livraison (10 décembre 2026)

### Inventaire préalable

- `effectif` : 140 collaborateurs pour SOPHAL.
- `pm_programmees` : 1 356 planifications PM.
- `employee_competency_catalog` : 0 compétence définie.
- `effectif_competency_assessments` : 0 évaluation de compétence.
- La table PM contient un responsable textuel, mais aucune relation nominative exploitable vers `effectif.id`.
- Les dates/heures de disponibilité, congés et horaires d'équipe ne sont pas encore structurés.

### Réalisation

Migration appliquée : `20261210220000_engineering_pm_resource_planning.sql`.

Nouvelles tables :
- `engineering_pm_resource_assignments` : affectations nominatives PM ↔ collaborateur, créneau début/fin, rôle, statut et notes.
- `engineering_pm_resource_assignment_history` : journal append-only des créations, modifications et annulations/suppressions.

Règles backend :
- Les références PM et personnel sont contrôlées dans la même société.
- Le collaborateur doit être actif à la date de l'intervention et sa date de recrutement doit être cohérente.
- L'équipement et son tag sont repris de la PM source, non fournis librement par le client.
- Les chevauchements horaires d'un même collaborateur sont rejetés dans un trigger transactionnel avec verrouillage consultatif par collaborateur.
- Les statuts actifs concernés par le conflit sont `planned` et `in_progress`.
- RLS activée sur les deux tables ; 4 policies d'affectation (lecture, création, modification, suppression) et 1 policy de lecture d'historique.
- Les écritures et lectures sont filtrées par permission `engPm` et périmètre équipement.
- Les fonctions trigger sont dans le schéma privé, SECURITY DEFINER avec search_path vide, et leur exécution directe est révoquée aux rôles clients.

Interface :
- Nouveau composant `src/EngineeringPmResourcePlanner.tsx`, intégré sous le calendrier PM.
- Affectation d'une PM à un collaborateur réel, sélection d'un créneau date/heure, rôle et notes.
- Consultation journalière, indicateurs de charge des affectations, changement de statut et modification contrôlée.
- Traductions FR/EN/AR et RTL arabe.
- Les permissions de création et de modification sont séparées dans le frontend ; RLS demeure la protection effective.
- Styles responsives dans `src/engineering.css`.

### Tests

- Test SQL transactionnel : création d'une affectation temporaire acceptée.
- Test SQL transactionnel : deuxième affectation du même collaborateur sur un créneau chevauchant rejetée avec SQLSTATE `23P01`.
- Test SQL transactionnel : journalisation INSERT exactement une fois.
- Transaction de test annulée ; aucune affectation de démonstration n'est conservée.
- Contrôle RLS : RLS active sur les deux tables ; 4 policies sur les affectations et 1 sur l'historique.
- Réconciliation après test : 140 collaborateurs et 1 356 PM conservés ; 0 affectation de test et 0 ligne d'historique de test persistantes.

### Limites / prochaine itération

- La planification vérifie les chevauchements entre affectations déjà enregistrées, mais ne peut pas encore calculer la disponibilité réelle en dehors des créneaux saisis.
- Le calendrier des congés, absences, rotations/équipes et horaires de travail reste à structurer.
- Les compétences et habilitations ne sont pas évaluées : le système ne les considère pas comme validées et ne bloque pas encore une affectation selon une compétence requise.
- La vue Gantt et la suggestion automatique de créneaux restent à réaliser.
- Le test de l'interface avec une session utilisateur réelle et plusieurs profils d'accès reste obligatoire avant de déclarer cette sous-phase achevée.

**État :** schéma et contrôles transactionnels backend implémentés ; interface intégrée ; TypeScript validé ; build GitHub Actions réussi ; build et déploiement Cloudflare Pages Production réussis le 10/12/2026 (commit `752da2fea5651dc66c7d8c47dc866519b28274fe`, preview `https://48294330.sophal-gmao.pages.dev`). Les tests E2E avec session authentifiée et profils réels restent à effectuer.


## 13. Indisponibilités du personnel — première couche de contrôle (10 décembre 2026)

### Modèle de données ajouté
- `public.engineering_employee_unavailability` : périodes nominatives d'indisponibilité avec début/fin, catégorie (absence, congé, formation, autre) et statut (en attente, approuvée, refusée, annulée).
- `public.engineering_employee_unavailability_history` : journal des créations, modifications et suppressions.
- Aucun détail médical ou motif sensible n'est demandé ni stocké par ce module.

### Contrôles backend
- RLS activée et policies limitées aux permissions du module Maintenance préventive.
- Une période approuvée ne peut pas chevaucher une affectation PM planifiée ou en cours.
- Une affectation PM planifiée/en cours est rejetée si elle chevauche une indisponibilité approuvée.
- Verrou consultatif commun par collaborateur utilisé dans les deux contrôles pour sérialiser les opérations concurrentes.
- Les périodes en attente, refusées ou annulées ne bloquent pas les affectations.

### Interface
- Ajout du formulaire d'indisponibilité dans le planning des ressources.
- Sélection d'un collaborateur existant, catégorie, date/heure de début et de fin, note facultative.
- Validation/annulation selon les permissions existantes.
- Traductions FR/EN/AR et styles responsive.

### Vérification et limites
- Test transactionnel de chevauchement exécuté ; l'affectation conflictuelle est rejetée par la base.
- Après rollback du test : 140 collaborateurs et 1 356 PM conservés ; 0 affectation réelle et 0 indisponibilité enregistrée.
- Le code est poussé sur `main` (commit `8840b69d6ca1336bab5f5b4df8ec673434bbd38a`).
- Le contrôle Vercel associé au commit est en échec à cause de la limite de build du compte (URL de statut indique `build-rate-limit`). La dernière version Cloudflare connue est encore liée au commit `752da2fea5651dc66c7d8c47dc866519b28274fe`; cette livraison frontend n'est donc pas déclarée déployée en production.
- La matrice des compétences/habilitations reste à relier aux tâches PM : le catalogue et les évaluations sont actuellement vides. Aucune qualification n'est présumée.


## 14. Gouvernance des compétences et habilitations — accès sécurisé (10 décembre 2026)

### État réel avant modification
- Effectif total : 140 collaborateurs ; actifs sans date de départ : 106.
- Catalogue des compétences : 0 ligne.
- Évaluations de compétences : 0 ligne.
- Formations / habilitations / certifications : 0 ligne.
- Les trois tables existaient déjà et disposaient de RLS, mais leurs policies limitaient les opérations à Owner/Admin.

### Modification appliquée
- Les tables `employee_competency_catalog`, `effectif_competency_assessments` et `effectif_development_records` utilisent désormais les permissions granulaires du module `engPeople`.
- Opérations séparées : view, create, edit, delete.
- Owner/Admin conservent l'accès via `private.has_module_permission`.
- Aucun rôle général n'a reçu de privilège supplémentaire : l'accès dépend des droits déjà affectés dans `user_module_permissions`.
- RLS reste activée ; aucune donnée de compétence, évaluation ou habilitation n'a été créée artificiellement.

### Vérification
- Les 12 policies attendues (4 par table) sont présentes.
- Effectif conservé : 140.
- Catalogue / évaluations / dossiers de développement : toujours 0 / 0 / 0.
- Security Advisor : avertissement Auth « leaked password protection disabled » toujours présent ; trois tables RLS sans policy sont également signalées (`account_login_aliases`, `engineering_equipment_sync_nonces`, `platform_user_account_controls`). Ces tables n'ont pas été modifiées, leur accès doit être vérifié séparément avant toute policy.

### Limites et suite
- Aucun lien entre une compétence requise et une tâche PM n'existe encore dans le schéma observé ; le contrôle de qualification ne doit donc pas bloquer une affectation PM tant qu'un référentiel de compétences requises par tâche / équipement n'a pas été défini et validé.
- L'interface de saisie des compétences et habilitations reste à intégrer dans le module Personnel.
- Cette étape est une modification backend uniquement : elle n'est pas présentée comme une livraison frontend ou un déploiement Cloudflare.
- Migration appliquée en base et enregistrée dans le dépôt : `20261211000000_delegate_competency_and_qualification_permissions.sql`.


## 15. Audit organisation et intégrité des affectations utilisateurs (11 décembre 2026)

### Contrôles de cohérence exécutés
- 11 sites, 8 directions/managements, 17 services, 4 départements et 17 unités.
- 124 affectations de rôles, 182 affectations de périmètre et 289 permissions de modules.
- Aucun doublon détecté pour les combinaisons utilisateur/rôle, utilisateur/périmètre ou utilisateur/module.
- Aucun utilisateur avec un nombre de rôles primaires différent de 1.
- Les 182 affectations de périmètre pointent vers une entité existante de la bonne société : 160 unités, 10 services et 12 magasins.
- Aucun écart site/unité/service détecté dans les relations actuelles.
- Les 4 départements historiques sont inactifs. Ils sont conservés tels quels ; aucune réactivation ou suppression automatique n'a été faite.

### Durcissement backend
- Ajout d'une validation polymorphique sur `user_scope_assignments`.
- Les nouveaux périmètres et les modifications doivent pointer vers le bon type d'entité et le même `company_id`.
- Types contrôlés : management, site, service, department, unit, warehouse et equipment.
- Un identifiant d'une autre société ou d'un type incorrect est rejeté par la base.
- Migration appliquée en base et enregistrée dans le dépôt : `20261211010000_validate_user_scope_assignment_targets.sql`.

### Tests et limites
- Test négatif exécuté : un UUID inexistant pour un périmètre `unit` est rejeté par le trigger.
- Réconciliation après test : les 182 affectations réelles sont toujours présentes.
- Les quatre départements inactifs nécessitent une décision métier avant toute réactivation ; ils ne sont pas considérés comme des erreurs techniques.
- Les tests authentifiés par profil et le parcours complet de modification/suppression depuis l'interface restent à effectuer.
- Cette étape est backend uniquement ; aucun nouveau build frontend ou déploiement Cloudflare n'est déclaré.


## 16. Validation de la hiérarchie des unités (11 décembre 2026)

### Constat
- Les 17 unités n'avaient pas de trigger de validation hiérarchique dédié, contrairement aux services, départements, équipements et entrepôts.
- Les services liés aux unités observées correspondent au site de l'unité.
- Trois relations unité/département existantes présentent un écart de site (U1, U4 et U5). Elles sont conservées sans correction automatique ; une validation métier est nécessaire.
- Les écarts Service affichés sur certains équipements ne sont pas automatiquement considérés comme des erreurs : les services d'équipe (ex. U2-OSD-TEAM / U3-OSD-TEAM) peuvent être distincts du service de rattachement général de l'unité. Aucun équipement n'a été modifié.

### Durcissement appliqué
- Ajout d'un trigger sur `org_units` à la création et lors d'une modification des champs de rattachement (site, service, département).
- Le trigger vérifie que le service et le département sont cohérents avec le site et les rattachements de l'unité.
- Les mises à jour des autres champs de l'unité ne déclenchent pas ce contrôle.
- Les données historiques ne sont ni réécrites ni supprimées.
- Migration appliquée et versionnée : `20261211020000_validate_org_unit_hierarchy.sql`.

### Test
- Mise à jour neutre de l'unité U2 acceptée.
- Tentative transactionnelle de rattacher U2 à un site incompatible rejetée.
- Après test, U2 conserve son site et son service initiaux ; les 17 unités restent présentes.
- Cette correction est backend uniquement. Aucun nouveau déploiement frontend n'est déclaré.


## 17. Protection des équipements Engineering dans Organisation (11 décembre 2026)

### Constat
- `org_equipment` contient 446 équipements pour la société auditée : 443 avec `source_system='engineering'` et 3 sans source Engineering.
- Les politiques RLS de la table interdisent volontairement les opérations de modification/suppression sur les équipements synchronisés depuis Engineering. Le module Organisation ne doit donc pas tenter de les modifier directement.
- L'ancienne logique de changement de Site tentait aussi de mettre `org_equipment.site_id` à NULL, alors que cette colonne est NOT NULL. Cette opération pouvait faire échouer la séquence après des écritures précédentes.

### Correctifs frontend
- Les équipements dont `source_system='engineering'` sont désormais en lecture seule dans Organisation : modification, archivage/réactivation et suppression sont désactivés dans cette vue.
- Les synchronisations de rattachement depuis Organisation ciblent uniquement les équipements non gérés par Engineering.
- Suppression de l'écriture invalide `site_id = NULL`.
- Des contrôles préalables bloquent le déplacement ou détachement d'un Service, d'une Unité ou d'un groupe de services lorsqu'il existe des équipements Engineering concernés. L'utilisateur est invité à effectuer d'abord la réaffectation dans le module Équipements.
- Les équipements Engineering ne sont ni modifiés ni supprimés par ces correctifs.

### Limites et validation
- Correctif frontend versionné dans `integrations/stock-pro/src/OrganizationManagement.tsx`.
- Les workflows GitHub de build et de vérification sont en cours pour le commit courant ; aucun déploiement Cloudflare n'est déclaré à ce stade.
- Les scénarios de déplacement restent à valider sur un environnement de test avec authentification Owner/Admin avant activation en production.
- Le prototype RPC transactionnel non validé a été retiré immédiatement ; aucune application frontend ne l'appelle.

## 18. Audit Utilisateurs & Personnel — rapprochement des comptes

### Référentiel et volumes observés
- `effectif` : 140 dossiers Personnel.
- `effectif_user_links` : 106 liens explicites entre dossier Personnel et compte de connexion.
- `company_members` : 124 adhésions de comptes à l’entreprise.
- `user_role_assignments` : 124 affectations de rôles.
- `user_scope_assignments` : 182 affectations de périmètre.
- Les 106 dossiers Personnel actifs sont tous reliés à un compte ; aucun dossier actif n’est sans compte.
- Les 34 dossiers Personnel inactifs ne sont reliés à aucun compte.
- 18 comptes d’entreprise ne disposent pas encore d’un dossier Personnel lié.
- Aucun lien orphelin et aucun lien sans adhésion d’entreprise n’a été détecté.
- Aucun employé actif avec date de départ n’a été détecté.
- Deux dossiers inactifs n’ont pas de date de départ ; aucune correction automatique n’a été appliquée.

### Modèle de liaison et contrôles
- La relation est centralisée dans `effectif_user_links` avec unicité par entreprise/employé et entreprise/utilisateur.
- Les clés étrangères vérifient que le dossier et le compte appartiennent à la même entreprise.
- La liaison manuelle ne change pas le statut du compte.
- Après liaison, `sync_effectif_user_scopes` synchronise les affectations historiques vers le périmètre central sans remplacer les permissions déjà accordées (`p_replace=false`).
- En cas d’échec de synchronisation, l’interface tente de supprimer le lien qui vient d’être créé ; si cette compensation échoue, un message explicite demande une vérification manuelle.
- L’interface actuelle permet le rapprochement et la gestion des affectations d’unités ; elle ne constitue pas encore un formulaire complet de modification des données RH (matricule, identité, fonction, contrat, dates).
- La désactivation d’un compte agit sur `company_members.is_active` et conserve les données/historiques. Le dernier Owner/Admin actif ne peut pas être désactivé ; l’auto-désactivation est bloquée. La réactivation passe par l’approbation après contrôle des permissions.
- Les politiques RLS de `effectif` et `effectif_user_links` sont réservées à Owner/Admin. Les rôles de délégation ne reçoivent donc pas automatiquement accès au dossier RH.
- Attention : les clés étrangères de `effectif_user_links` comportent `ON DELETE CASCADE` vers le dossier Personnel et l’adhésion. Une suppression physique du dossier ou de l’adhésion supprimerait le lien. Préférer l’archivage/désactivation et préserver les historiques ; aucune suppression n’a été exécutée.

### Protection des données et suite
- Aucun compte Auth, mot de passe, rôle, périmètre ou dossier Personnel n’a été modifié pendant cet audit.
- Aucun lien n’a été créé automatiquement pour les 34 dossiers non liés : les correspondances doivent être validées explicitement pour éviter les associations erronées.
- Les deux dossiers inactifs sans date de départ doivent être vérifiés avec les RH avant correction.
- Prochaine étape : compléter le cycle de vie RH avec modification contrôlée, archivage/réactivation du dossier, historique des changements et règles explicites de synchronisation compte ↔ employé, sans suppression physique.
- Les permissions `engPeople` restent à attribuer explicitement aux utilisateurs concernés ; l’existence des politiques RLS ne donne pas automatiquement des droits aux membres dont les indicateurs sont à `false`.

## 19. Cycle de vie des dossiers Personnel — modification, archivage et historique

### Implémentation base de données
- Nouvelle table `public.effectif_history` : snapshots JSONB avant/après, action INSERT/UPDATE/DELETE, date et acteur.
- RLS activée ; lecture réservée aux Owner/Admin de la même entreprise. Aucun droit direct d’écriture n’est accordé aux utilisateurs authentifiés.
- Trigger `private.capture_effectif_history` : historise les changements, y compris les suppressions physiques éventuelles, sans supprimer l’historique.
- Trigger `private.validate_effectif_lifecycle` : lors d’un changement de statut/date de départ, impose une date de départ à un dossier inactif, interdit une date de départ sur un dossier actif et interdit une date antérieure à la date de recrutement.
- Trigger `private.touch_effectif_updated_at` : maintient automatiquement `updated_at` à chaque modification.
- Aucun dossier n’a été créé, modifié, archivé ou supprimé lors des tests. Les tests de validation et de journalisation ont été exécutés dans des sous-transactions annulées ; `effectif_history` reste à 0 ligne après les tests.

### Interface Utilisateurs & Personnel
- Ajout d’un formulaire Owner/Admin pour modifier les données RH existantes : matricule, identité, service, fonction, rôle Personnel, site, e-mail RH, téléphone, type de contrat et dates.
- Validation du matricule et des champs obligatoires, du couple CDI/CDD et de la cohérence des dates de recrutement/départ.
- Archivage et réactivation du dossier via le statut RH, avec date et commentaire de départ ; aucun bouton de suppression définitive n’est proposé.
- Ajout d’une chronologie des 20 derniers événements du dossier, avec date, type d’action et champs modifiés.
- Clarification affichée dans le formulaire : le statut RH est indépendant du statut du compte de connexion ; l’e-mail RH ne change pas l’identifiant Auth. L’accès au compte se gère séparément dans Utilisateurs.
- Les liens entre dossiers Personnel et comptes ne sont pas modifiés lors d’une édition RH ; les rôles Auth, permissions et périmètres restent inchangés.

### Vérification et limites
- GitHub Verify : TypeScript, audit des dépendances et production build réussis pour le commit `6acb4aa069e3a898dc398ee772fec30c035a1a1e`.
- La migration de cycle de vie et la migration `updated_at` ont été appliquées au projet Supabase ; tests SQL de garde-fou et de rollback réussis.
- Le déploiement Cloudflare Pages de production pour le commit ci-dessus a été lancé ; son statut final doit être confirmé avant d’annoncer la mise en ligne.
- Les tests E2E avec une session authentifiée Owner/Admin et la vérification visuelle sur téléphone restent à réaliser.
- Les deux dossiers inactifs sans date de départ restent inchangés ; leur date réelle doit être validée par les RH avant toute correction.

## 20. Intégrité des comptes, liaisons RH et protection Owner

### Audit des données (lecture seule)
- `effectif` : 140 dossiers RH ; 106 actifs et 34 inactifs.
- `effectif_user_links` : 106 liens ; chaque employé actif possède exactement un compte lié.
- Aucun doublon sur `(company_id, effectif_id)` ou `(company_id, user_id)`.
- Aucun lien orphelin vers `company_members` ou `effectif`.
- Les 34 dossiers RH inactifs ne sont pas liés à un compte.
- Les 106 comptes liés se répartissent entre 105 accès en attente/inactifs et 1 accès actif. Aucun compte actif n'est associé à un dossier RH inactif.
- Les statuts ont été conservés ; aucune activation automatique ni modification de rôle/permission n'a été effectuée.

### Contrôles d'interface
- Le rôle `owner` est maintenant exclu de la liste des comptes modifiables.
- La sauvegarde du formulaire utilisateur refuse explicitement toute modification d'un compte Owner.
- La désactivation d'un compte Owner est bloquée, indépendamment de son e-mail.
- La protection existante contre l'auto-désactivation et la désactivation du dernier administrateur actif est conservée.
- Les opérations RH (archivage/réactivation) restent indépendantes de l'activation du compte utilisateur.

### Limites et suite
- La protection Owner ajoutée ici est un garde-fou d'interface. Les procédures Edge Function et les politiques RLS/SQL doivent encore être auditées pour garantir la même règle côté serveur.
- Les comptes en attente ne doivent être activés qu'après validation individuelle de leurs permissions et périmètres.
- Aucun compte, lien RH, rôle ou droit n'a été modifié par cet audit.

## 21. Protection Owner au niveau PostgreSQL

- Fonction privée `private.protect_company_owner_membership()` et trigger `protect_company_owner_membership` appliqués sur `company_members`.
- Toute modification du rôle ou du statut actif d'un membre dont le rôle actuel est `owner` est refusée ; la suppression de son adhésion est également refusée.
- Le trigger est indépendant de l'interface et protège également les requêtes directes et les opérations privilégiées qui passent par PostgreSQL.
- Tests SQL transactionnels : tentative de changement de statut Owner bloquée ; tentative de suppression Owner bloquée ; le trigger est activé. Aucun changement de donnée n'a été conservé.
- Migration synchronisée dans GitHub : `supabase/migrations/20261211060000_protect_company_owner_membership.sql`.
- Les fonctions Edge `update-team-user` et `approve-team-user` possèdent déjà leurs propres contrôles Owner ; ces contrôles sont conservés.
- Build/CI du commit contenant la migration en attente de vérification avant tout nouveau déploiement.

## 22. Approbation sécurisée des comptes issus du Personnel

- Audit des 105 comptes employés en attente : 65 disposent d'au moins un périmètre `can_view`, 40 n'en disposent pas ; seulement 2 disposent d'au moins une permission de consultation de module.
- Les 106 lignes de `effectif_user_links` correspondent exactement aux comptes Auth : 106 correspondances `app_metadata.employee_id`, aucun compte Auth manquant et aucune discordance d'identifiant.
- Correction de `approve-employee-user` : refus si le compte est déjà actif ; vérification du dossier employé actif dans la même société ; vérification du lien officiel `effectif_user_links` ; obligation d'au moins un périmètre `user_scope_assignments.can_view` ; obligation d'au moins une permission `user_module_permissions.can_view` ; contrôle du mot de passe temporaire conservé.
- La fonction Edge est redéployée et active en version 3, avec JWT obligatoire.
- Les comptes en attente restent en attente : aucune activation automatique, aucun changement de rôle ou de permission, aucune modification de données RH.
- Les 40 comptes sans périmètre doivent recevoir une affectation de consultation valide avant approbation ; les comptes sans permission module doivent également être configurés. Cette règle est intentionnelle et évite l'activation d'un compte sans périmètre opérationnel.

## 23. Contrôle commun des deux circuits d'approbation

- Le flux d'approbation réellement utilisé par l'écran Utilisateurs (`approve-team-user`) vérifie désormais aussi le lien officiel `effectif_user_links` lorsque le compte porte `app_metadata.employee_id`.
- Le flux spécialisé `approve-employee-user` applique les mêmes exigences : compte en attente, dossier RH actif dans la société, lien RH officiel, périmètre de consultation, permission de module et remplacement du mot de passe temporaire.
- Les deux Edge Functions ont été redéployées avec JWT obligatoire. Les comptes non liés à un dossier RH conservent le parcours standard ; les comptes provisionnés depuis le Personnel doivent satisfaire les contrôles RH.
- Le tableau d'éligibilité observé sur les 105 comptes RH en attente : 2 remplissent actuellement les conditions de périmètre et permission module ; 63 ont un périmètre mais pas encore de permission module ; 40 n'ont pas de périmètre. Aucun compte n'a été activé par ces vérifications.


## 24. Tableau de préparation des comptes et activation contrôlée

### Préparation technique
- Ajout de l'Edge Function account-approval-readiness (JWT obligatoire, Owner/Admin uniquement, réponses sans cache).
- La fonction consolide, pour chaque adhésion inactive, les permissions de consultation des modules, les périmètres can_view, le lien officiel effectif_user_links, l'état actif du dossier Personnel et le drapeau Auth must_change_password.
- Les métadonnées Auth ne sont pas exposées au navigateur : l'interface reçoit uniquement des indicateurs de préparation et les motifs de blocage.
- L'écran Utilisateurs affiche les comptes prêts, les comptes sans périmètre, ceux sans permissions et ceux qui nécessitent encore un contrôle RH/sécurité. Les compteurs « sans périmètre » et « sans permissions » sont indépendants et peuvent se chevaucher ; le compteur « les deux manquants » explicite ce chevauchement.
- En sélectionnant un compte, le panneau de configuration expose les motifs exacts et guide vers l'affectation du périmètre et la matrice de permissions. L'interface ne crée aucun droit ni périmètre automatiquement.

### Activation sécurisée
- Le bouton « Approuver et activer » reste désactivé tant que l'état de préparation n'est pas vérifié ou qu'un contrôle échoue.
- L'administrateur doit d'abord enregistrer les permissions et les affectations, puis confirmer explicitement l'activation.
- Au clic, l'interface relit les permissions et périmètres depuis Supabase ; l'Edge Function approve-team-user demeure l'autorité finale et vérifie également le lien RH officiel, le dossier actif et le changement du mot de passe temporaire.
- L'approbation ne sauvegarde plus silencieusement une matrice non enregistrée avant d'activer le compte.
- Aucun compte n'a été activé et aucune permission ou affectation réelle n'a été modifiée pendant cette implémentation.

### État observé au 11 décembre 2026
- 105 adhésions inactives analysées.
- 40 comptes n'ont ni périmètre de consultation ni permission de consultation de module.
- 63 comptes disposent d'un périmètre, mais aucune permission de consultation de module.
- 2 comptes disposent d'un périmètre et d'une permission de module, mais restent bloqués par le remplacement du mot de passe temporaire.
- Les 105 comptes portent encore le drapeau must_change_password=true ; par conséquent, 0 compte n'est actuellement prêt à être activé.
- Ces catégories sont des contrôles de préparation, pas des changements de statut. Les comptes restent inactifs jusqu'à une action individuelle autorisée.

### Déploiement et vérification
- Edge Function account-approval-readiness déployée active en version 1 avec JWT obligatoire.
- Les fichiers d'interface et la fonction sont synchronisés dans GitHub (main).
- La validation GitHub du dernier commit et le déploiement Cloudflare Pages doivent être confirmés avant d'annoncer la mise en production de l'interface.
- Les tests E2E authentifiés Owner/Admin et la vérification visuelle responsive restent à exécuter.


## 25. Correction du contrôle de préparation des comptes Auth

- Incident remonté : l'interface affichait « État des accès non vérifié : Edge Function returned a non-2xx status code ».
- Analyse des journaux Supabase : la fonction `account-approval-readiness` répondait HTTP 400 parce qu'une seule recherche `auth.admin.getUserById` en erreur faisait échouer l'ensemble du contrôle des 105 comptes en attente.
- Correction : chaque identité Auth est maintenant vérifiée indépendamment. Une identité introuvable ou non vérifiable est signalée comme « Non vérifiée » avec le motif `auth_account_unavailable`; les autres comptes restent contrôlables.
- La fonction ne renvoie toujours aucune métadonnée Auth brute au navigateur. L'échec d'une vérification ne rend jamais un compte activable : le contrôle reste bloquant et l'approbation serveur demeure l'autorité finale.
- Edge Function redéployée en version 2, JWT requis.
- Interface mise à jour pour afficher le statut « Non vérifié » et le motif de contrôle manuel.
- Aucun compte activé et aucune permission/périmètre modifié par ce correctif.
- À confirmer après publication frontend : actualisation du tableau depuis une session Owner/Admin et comparaison des résultats avec les contrôles d'approbation.


## 26. Reconstruction complète Users & Organization Management — IAM V2

### Architecture canonique
- Nouveau module frontend unique : \`UserOrganizationManagement\`, avec six espaces : Users, Personnel, Organization, Assignments, Roles & Permissions, Activity History.
- Tables canoniques : \`iam_user_profiles\`, \`iam_personnel\`, \`iam_user_personnel_links\`, \`iam_org_nodes\`, \`iam_assignments\`, \`iam_reporting_lines\`, \`iam_roles\`, \`iam_user_roles\`, \`iam_role_permissions\`, \`iam_user_permissions\`, \`iam_activity_history\`, \`iam_personnel_history\`, \`iam_competency_catalog\`, \`iam_personnel_competency_assessments\`, \`iam_personnel_development_records\`.
- Auth Supabase reste séparé. Les UUID Auth et les identités existantes n'ont pas été recréés ni supprimés.
- \`company_members\` est conservée uniquement comme relation d'appartenance à l'entreprise et statut actif/inactif. Sa colonne de rôle redondante a été supprimée ; les rôles canoniques sont dans \`iam_user_roles\`.
- Rôles système Owner, Admin, Manager, Shift Leader, Supervisor, Technician, Storekeeper et Read Only ; rôles personnalisés configurables dans l'interface.
- Matrice d'actions View/Create/Edit/Delete/Approve/Assign/Export/Manage, par module et nœud organisationnel.
- Owner global protégé au niveau base : rôle Owner non supprimable/rétrogradable, adhésion Owner non supprimable/désactivable/modifiable. La protection distingue l'identité Owner historique et l'Owner actif autorisé à accéder au système.

### Migration des données et remise à zéro
- Comptes et adhésions conservés : 124 ; profils IAM : 124 ; rôles principaux migrés : 124.
- Dossiers Personnel migrés : 140 ; liens officiels compte–Personnel conservés : 106.
- Structure SOPHAL migrée : 57 nœuds organisationnels avec conservation des UUID de structure historique.
- Nouvelles affectations utilisateurs/personnel : 0 ; affectations d'entrepôt : 0 ; permissions individuelles : 0 ; permissions de rôles : 0. Aucun périmètre ou droit n'a été inventé ou attribué automatiquement.
- Les anciennes affectations \`user_scope_assignments\` (182), \`effectif_unites\` (254) et accès directs entre utilisateurs/entrepôts (12) n'ont pas été migrés : elles restent dans les snapshots privés de sauvegarde et ne donnent plus d'accès.
- Anciennes permissions \`user_module_permissions\` (289) remises à zéro dans la nouvelle architecture.
- Les 124 affectations de rôles historiques ont été migrées vers \`iam_user_roles\`; vérification : une affectation principale par compte.
- Deux identités historiques portent le rôle Owner : une adhésion Owner active et une inactive. Les deux identités et rôles sont conservés et protégés ; seule l'adhésion active bénéficie du bypass global.

### Retrait de l'ancien système
- Après sauvegarde et vérification des dépendances, suppression des anciennes tables : \`user_scope_assignments\`, \`user_module_permissions\`, \`user_role_assignments\`, \`user_role_catalog\`, \`effectif_user_links\`, \`effectif_unites\`, \`effectif\`, \`warehouse_user_access\`, \`org_units\`, \`org_services\`, \`org_departments\`, \`org_sites\`, \`org_managements\`.
- Snapshots privés \`sophal_gmao_v2_pre_iam_20261211_*\` conservés.
- Les tables métier non exclusivement organisationnelles sont conservées. Leurs références de site/département/service/unité ont été reliées à \`iam_org_nodes\` par clés étrangères composites et triggers de synchronisation.
- Les fonctions métier et modules frontend ont été basculés vers les nœuds IAM. Les composants d'ancienne gestion Utilisateurs/Organisation ont été retirés.
- Tables de compétences et historique renommées sous \`iam_*\`; historique et validation du cycle de vie déplacés sur \`iam_personnel\`.
- Connexion Employé et changement initial du mot de passe utilisent maintenant les liens IAM facultatifs et le dossier Personnel canonique.

### Sécurité, validation et limites
- Les policies RLS des profils, Personnel, rôles, permissions, affectations, structure, compétences et historique utilisent les helpers IAM et les permissions serveur.
- Les Edge Functions IAM vérifient les rôles et permissions au backend ; la préparation d'un compte n'active pas un compte. L'approbation reste explicite et vérifiée côté serveur.
- Frontend : GitHub Verify et Preview build réussis sur le commit \`b1956680aa7f43445e23763cd168e259cceb2dc1\`.
- Les contrôles de schéma, comptages, références FK et absence des anciennes tables ont été vérifiés après migration. Les identités Owner actives/inactives sont confirmées et protégées.
- Tests UI authentifiés bout-en-bout, scénarios multi-rôles réels, validation visuelle mobile et test utilisateur restent à exécuter. Aucun compte non-Owner ne reçoit de permissions tant que le Owner ne configure pas la matrice.
- Le déploiement Cloudflare du frontend reconstruit doit être confirmé séparément avant d'annoncer la mise en production.

## 27. Vérification post-migration IAM V2 et publication — 11 décembre 2026

### Intégrité des données et identités
- Le schéma public ne contient plus les anciennes tables de gestion des utilisateurs, affectations, Personnel et organisation retirées lors de la reconstruction. org_equipment est conservée comme table métier d'équipements, pas comme ancien référentiel organisationnel.
- Les snapshots privés pré-migration sont présents dans private.sophal_gmao_v2_pre_iam_backup_manifest_20261211. Ils couvrent notamment 124 adhésions, 140 dossiers Personnel, 106 liens compte–Personnel, 124 affectations de rôles, 182 anciennes affectations de périmètre, 289 anciennes permissions module, 254 liens Personnel–unités et les structures organisationnelles.
- Comptes : 107 identités dans auth.users, et les 107 possèdent une adhésion SOPHAL. company_members contient 124 lignes ; 17 adhésions historiques ne correspondent à aucune identité Auth. Elles sont conservées, signalées comme non vérifiées et non activables ; aucune identité Auth n'a été supprimée ou recréée.
- 124 profils IAM et 124 affectations de rôles conservés. Les 140 dossiers Personnel et les 106 liens compte–Personnel correspondent exactement aux snapshots pré-migration (0 dossier manquant, 0 dossier supplémentaire, 0 lien manquant, 0 lien supplémentaire).
- Owner actif confirmé : rôle primaire owner, adhésion active. Une seconde adhésion Owner historique est inactive ; elle est conservée. Les deux identités/rôles restent protégés.

### Affectations, rôles et organisation
- iam_assignments : 0 ligne ; iam_reporting_lines : 0 ligne. Les anciennes affectations ne sont pas réinjectées.
- iam_user_permissions : 0 ligne ; iam_role_permissions : 0 ligne. Aucun accès module ou périmètre n'a été attribué automatiquement.
- Catalogue : 8 rôles système uniquement (Owner, Admin, Manager, Shift Leader, Supervisor, Technician, Storekeeper, Read Only). Les 17 rôles personnalisés importés de l'ancienne architecture, tous sans affectation ni permission, ont été sauvegardés dans private.sophal_gmao_v2_pre_iam_custom_roles_20261211 puis supprimés du catalogue actif. Le catalogue Custom Roles démarre à 0.
- Organisation : 57 nœuds (8 directions, 4 départements inactifs/archivés, 17 services, 17 unités, 11 sites). Aucun nœud Équipe n'est créé sans données réelles.
- Les associations historiques incomplètes (services sans parent et départements archivés) sont conservées sans inventer de rattachement ni réactiver les structures.

### Dépendances métier et sécurité
- Les clés étrangères composites des équipements, projets, pièces, demandes et entrepôts pointent vers iam_org_nodes. Contrôle des enregistrements existants : aucun équipement, projet, détail de pièce ou demande de pièce sans nœud organisationnel canonique.
- Recherche PostgreSQL des fonctions publiques/privées : aucune référence restante aux anciennes tables user_scope_assignments, user_module_permissions, user_role_assignments, effectif, effectif_user_links, effectif_unites, org_units, org_services, org_sites, org_departments ou org_managements.
- Les 16 tables IAM contrôlées ont RLS activé et au moins une policy. Les journaux d'activité sont alimentés par des triggers sur les profils, rôles, permissions, Personnel, structure, affectations et relations hiérarchiques.
- Tests SQL transactionnels réussis : désactivation/suppression de l'Owner actif refusées ; rétrogradation de son rôle primaire refusée ; affectation avec type de nœud incorrect refusée ; relation hiérarchique auto-référente refusée. Les transactions de test ont été annulées et n'ont laissé aucune donnée de test.

### Correction de l'erreur Edge Function non-2xx
- L'ancienne Edge Function account-approval-readiness est retirée et renvoie volontairement HTTP 410. L'ancienne interface encore en cache continuait à appeler cet endpoint.
- Le nouveau composant UserOrganizationManagement appelle iam-account-readiness (JWT requis, version active 4) et consomme le modèle de données IAM. L'endpoint a été optimisé : une lecture Auth paginée remplace les appels individuels par compte, pour éviter les délais/rate limits. Il ne dépend plus de l'ancienne API.
- Frontend GitHub Verify et Preview build : succès sur ef05e73471e043e030ae3e32ebf0a7e53d55a85c.
- Cloudflare Pages production : dernier build et déploiement confirmés réussis, deployment 2ff6524d-0d0b-42cd-abb5-cec728a4f5ae, commit 053f314950ec3b60a25c68ee32462e7437733e2b, URL versionnée https://2ff6524d.sophal-gmao.pages.dev et alias de production https://sophal-gmao.pages.dev.
- Après publication, un rechargement forcé du navigateur (Ctrl + F5) est nécessaire pour remplacer un éventuel bundle PWA/JavaScript ancien. L'invocation authentifiée de iam-account-readiness depuis la nouvelle interface et le test utilisateur réel restent à confirmer après cette actualisation.

### Points encore ouverts
- Les 17 adhésions sans identité Auth doivent être examinées individuellement avant toute action ; elles n'ont pas été supprimées.
- Tous les comptes non-Owner restent sans affectation et sans permissions explicites tant que le Owner ne configure pas la matrice. Aucun compte n'a été activé.
- Les tests E2E avec plusieurs comptes réels, la vérification visuelle responsive/mobile et les scénarios de connexion avec mots de passe existants restent à exécuter.
- L'alerte Supabase Auth concernant la protection contre les mots de passe compromis reste à traiter dans la configuration Auth ; elle n'est pas considérée comme corrigée.
## 28. Durcissement du RPC d'affectation de rôle IAM
- L'advisor Supabase a détecté le RPC public iam_set_primary_role comme SECURITY DEFINER exécutable par authenticated.
- Le wrapper public est maintenant SECURITY INVOKER. Le contrôle privé iam_is_owner dispose uniquement du droit EXECUTE nécessaire pour être appelé par le wrapper ; le helper reste dans le schéma privé non exposé.
- Le RPC conserve les contrôles auth.uid(), iam.users.assign / iam.roles.manage, appartenance cible, interdiction d'attribuer Owner et protection du rôle Owner.
- Le test transactionnel exécuté sous le rôle PostgreSQL authenticated, avec le JWT Owner simulé, a confirmé qu'une affectation de rôle autorisée passe sous RLS ; transaction annulée après test, aucune affectation modifiée.
- La policy permissive redondante iam_history_select a été retirée ; la policy iam_activity_history_select conserve les mêmes droits effectifs.
- Après correction, l'advisor sécurité ne signale plus de fonction SECURITY DEFINER publique exécutable par authenticated. Le seul avertissement restant est auth_leaked_password_protection désactivé.

## 29. Finalisation des parcours Personnel, affectations et connexion — 11 décembre 2026

### Interface IAM
- La matrice d'accès des onglets et actions IAM est maintenant calculée à partir des lignes iam_user_permissions et iam_role_permissions (module iam.users/personnel/organization/assignments/roles/history), avec priorité aux refus explicites. Le contrôle backend reste assuré par RLS et les Edge Functions.
- Le module Personnel affiche les affectations canoniques et le responsable hiérarchique, au lieu de présenter les anciennes étiquettes de service/site comme des affectations courantes.
- Les affectations groupées acceptent maintenant les utilisateurs ou les dossiers Personnel. Les affectations restent vides tant que le Owner ne les crée pas.
- La relation hiérarchique permet désormais un sujet et un responsable de type Utilisateur ou Personnel. Une relation existante est mise à jour, les anciennes relations restent consultables, et l'arrêt est historisé.
- La policy SELECT de iam_reporting_lines permet la lecture aux responsables disposant de iam.assignments.assign.
- Le déclencheur de hiérarchie vérifie l'activité du sujet et du responsable, l'auto-référence, les cycles et les chevauchements temporels. Un test transactionnel a révélé puis corrigé deux défauts SQL (ambiguïté de variable et CTE récursive sans WITH RECURSIVE). Le test de cycle Personnel A → Personnel B → Personnel A est maintenant rejeté ; rollback confirmé, 0 relation hiérarchique de test conservée.
- Le compteur Personnel sans affectation exclut les dossiers inactifs.

### Nettoyage et contrôles
- 17 rôles personnalisés/historiques non utilisés ont été sauvegardés en privé puis retirés du catalogue actif. Le catalogue comporte exactement 8 rôles système et 0 rôle personnalisé initial.
- Le composant Personnel/compétences pointe vers iam_competency_catalog, iam_personnel_competency_assessments et iam_personnel_development_records ; la table historique est iam_personnel_history.
- La requête obsolète reports_to_user_id a été retirée du chargement IAM, car la relation hiérarchique est maintenant gérée par iam_reporting_lines.
- Aucun ancien nom de table effectif, org_units, org_services, org_sites, user_scope_assignments, user_module_permissions ou user_role_assignments n'est encore référencé par les fonctions SQL publiques/privées ou les vues publiques/privées contrôlées.
- Tests transactionnels : la désactivation et la suppression de l'Owner actif restent refusées par le trigger company_members ; la suppression/rétrogradation du rôle Owner reste refusée par iam_user_roles_owner_guard ; la relation hiérarchique cyclique est refusée. Aucun compte, rôle Owner, affectation métier ou permission utilisateur n'a été modifié par les tests.

### Connexion et publication
- L'Edge Function employee-login avait une référence à authAccount avant sa déclaration dans le chemin de connexion d'un compte en attente. L'ordre de lecture Auth a été corrigé ; un compte en attente peut toujours effectuer son changement initial de mot de passe, mais un compte inactif ayant déjà changé son mot de passe ne peut pas se connecter avant activation.
- employee-login est redéployée en version active 11 (JWT non requis pour ce flux de connexion, validation des identifiants et limitation de tentatives conservées).
- GitHub Verify et Preview build réussis sur le commit 053f314950ec3b60a25c68ee32462e7437733e2b. Cloudflare Pages build/deploy réussis sur le même commit : deployment 2ff6524d-0d0b-42cd-abb5-cec728a4f5ae.
- Le test authentifié de iam-account-readiness depuis une session navigateur réelle reste à faire après actualisation forcée. Aucun journal Edge récent ne permet encore de confirmer une nouvelle invocation après la publication.

### Limites restantes
- 17 adhésions historiques ne correspondent à aucune identité Auth ; conservées et non activables. Elles nécessitent une revue individuelle.
- Les 105 utilisateurs Auth en attente restent sans affectation et sans permissions globales explicites ; l'Owner doit configurer la matrice et les affectations avant activation.
- Aucun E2E multi-comptes, test visuel mobile complet ou test réel de connexion avec un compte utilisateur standard n'est déclaré terminé.
- Le warning Supabase Auth auth_leaked_password_protection reste ouvert.


## 30. Tests complémentaires IAM V2 — 11 décembre 2026

### RLS réel sous deux identités
- Simulation SQL transactionnelle avec le rôle PostgreSQL \`authenticated\` et le JWT de l'Owner actif : visibilité des 124 adhésions, 124 profils IAM, 140 dossiers Personnel et 57 nœuds organisationnels ; 0 affectation visible car aucune n'est configurée.
- Même contrôle avec un compte Technician actif : visibilité limitée à sa propre adhésion, son profil et son dossier Personnel lié ; 0 autre dossier Personnel, 0 nœud organisationnel et 0 affectation visibles.
- Tentatives d'écriture sous cette identité Technician sans permission : INSERT d'une affectation et INSERT d'un nœud organisationnel refusés par RLS. Les transactions de test ont été annulées.

### Parcours métier testés en transaction et annulés
- Création d'un rôle personnalisé temporaire et d'une permission limitée à un nœud : succès.
- Création d'une équipe sous une unité, modification, puis archivage : succès.
- Création, modification et passage à l'état inactif d'un dossier Personnel avec date de départ valide : succès.
- Affectation individuelle, transfert entre nœuds, puis désaffectation : succès.
- Affectation groupée de deux dossiers Personnel, transfert des deux affectations, puis désaffectation : succès.
- Rétrogradation du rôle primaire Owner : refusée par le trigger de protection.
- Création d'une relation hiérarchique Technician → Owner, puis tentative inverse Owner → Technician : la seconde relation a été rejetée comme cycle.
- Après rollback : 140 Personnel, 57 nœuds, 106 liens compte–Personnel, 124 rôles attribués, 0 affectation, 0 rôle personnalisé, 0 permission utilisateur et 0 permission de rôle. Aucun compte Auth ni compte Owner n'a été modifié.

### Correction vérifiée de l'erreur « Edge Function returned a non-2xx status code »
- Le journal Edge Supabase montre une invocation POST authentifiée de \`iam-account-readiness\` répondant HTTP 200 le 11 décembre à 12:37:11 UTC, version active 4, durée 2,6 s. Le chemin actuel ne renvoie donc plus le non-2xx observé dans l'ancienne interface.
- Cette preuve confirme l'appel serveur depuis la session Owner après publication. Le contrôle visuel final dans le navigateur après \`Ctrl + F5\` reste utile pour éliminer un ancien bundle mis en cache.

### Publication et limites
- GitHub Verify et Preview build sont réussis sur le HEAD \`0fbf6bdbbb836e15ad3aa13259702eccd3790a8a\` (documentation et validation).
- Le dernier bundle applicatif publié reste le commit \`053f314950ec3b60a25c68ee32462e7437733e2b\`, Cloudflare deployment \`2ff6524d-0d0b-42cd-abb5-cec728a4f5ae\`, build et deploy réussis.
- Restent à faire : parcours E2E complets avec plusieurs comptes Auth réels, vérification visuelle responsive/mobile, et validation manuelle du parcours de création de compte et de changement du mot de passe initial. Aucun compte de test n'a été créé pour ne pas ajouter d'identité fictive.


## 31. Alignement du Owner Control Center sur IAM V2

- L'ancien bloc de gestion globale des comptes dans \`OwnerControlCenter\` appelait \`owner-user-admin\`, endpoint volontairement retiré (HTTP 410) pendant la reconstruction IAM.
- Le bloc a été remplacé par un accès direct au module central \`User & Organization Management\` (route \`users\`). Il n'existe plus d'appel frontend à \`owner-user-admin\` depuis Owner Control Center.
- Les actions de gestion des adhésions, rôles, permissions, affectations et historique restent centralisées dans IAM V2. Le Owner Control Center ne peut plus désactiver globalement ni supprimer une identité Supabase Auth.
- La navigation utilise le même état de route de l'application et le Owner conserve l'accès au module IAM via son rôle système.
- Aucun compte, statut, rôle, permission ou identité Auth n'a été modifié par ce changement.

## 32. Audit complémentaire des dépendances Engineering ↔ Warehouse

### Références canoniques et intégrité
- Volumes contrôlés : 446 équipements, 1 002 pannes/WO, 1 356 PM planifiées, 1 331 PM réalisées, 2 598 enregistrements Operating Time, 14 demandes de pièces, 14 lignes de demande, 2 liens WO-demande et 24 mouvements de stock.
- Les clés étrangères composites relient les pannes et PM à \`org_equipment\`, les techniciens et créateurs à \`iam_personnel\`, les PM réalisées à leur PM planifiée, les lignes de demandes aux demandes/produits/entrepôts et les demandes aux équipements et nœuds IAM.
- Les contrôles d'orphelins ont retourné 0 panne sans équipement, 0 panne sans technicien/créateur Personnel référencé, 0 PM sans équipement, 0 PM réalisée sans PM planifiée/technicien, 0 ligne de demande sans demande/produit, 0 demande sans nœud organisationnel et 0 lien WO-demande sans WO/demande ou avec société incohérente.
- Quatre lignes de demande ont \`warehouse_id IS NULL\` : ce sont des demandes non encore affectées à un entrepôt (dont les demandes soumises en attente de traitement) ou des demandes annulées ; elles ne constituent pas des références orphelines. Une demande générale n'a pas d'équipement, ce qui reste autorisé par le modèle.
- Les 2 liens WO-demande existants pointent vers des pannes et demandes de la même entreprise. Aucune écriture ni correction n'a été faite.

### Statuts et historique de stock
- Les 14 demandes comprennent 12 annulées et 2 soumises. Les deux demandes soumises n'ont pas encore d'entrepôt affecté ; elles restent en attente de traitement.
- Les 24 mouvements comprennent 5 mouvements de stock initial et des mouvements d'ajustement, de demande et de compensation. Neuf lignes portent \`reference_type='test_request_reversal'\` : elles sont conservées dans le ledger, car un mouvement de stock est un historique comptable et ne doit pas être supprimé ou réécrit automatiquement. Ces lignes et les demandes annulées associées devront être revues par le responsable Stock avant toute décision de nettoyage.
- Les stocks ne sont pas modifiés par cet audit.

### Sécurité des tables de service
- \`account_login_aliases\`, \`engineering_equipment_sync_nonces\` et \`platform_user_account_controls\` ont RLS activé, aucune policy client, et uniquement des privilèges de table \`postgres\` / \`service_role\` ; aucun privilège \`anon\` ou \`authenticated\` n'a été détecté.
- Volumes actuels : 1 alias de connexion, 0 nonce et 0 contrôle de compte. \`account_login_aliases\` reste utilisée par l'Edge Function \`employee-login\` via service_role ; aucune policy client ne doit être ajoutée. Les tables nonce et platform controls restent conservées jusqu'à l'achèvement de l'audit de leurs usages.
- Les 26 tables privées de snapshots et leur manifeste restent privées, RLS activé, sans policies ni privilèges client. Les findings Supabase Advisor \`rls_enabled_no_policy\` sur ces snapshots et sur les trois tables service-only sont informatifs dans cette configuration ; ils ne justifient pas d'ouvrir l'accès client.
- L'avertissement \`auth_leaked_password_protection\` reste le seul finding de sécurité actif nécessitant une configuration Auth dédiée. Aucun outil de ce projet ne permet de modifier ce réglage Auth ; il reste à activer dans les paramètres Supabase Auth.
