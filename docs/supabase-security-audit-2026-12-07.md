# Audit sécurité Supabase — SOPHAL GMAO
Date: 2026-12-07
Projet Supabase: `hjuidamnavreywfguhww`
Périmètre: schéma public, fonctions exposées RPC, contrôles Supabase Security Advisor.

## Résumé exécutif

Audit initial en lecture seule, suivi de six migrations ciblées et vérifiées. Aucune quantité de stock, aucun mouvement, aucune adhésion utilisateur et aucune permission de module n'ont été modifiés.

### RLS activé sans policy (2 tables)

- `public.account_login_aliases`
- `public.engineering_equipment_sync_nonces`

Ces deux tables ne sont pas directement lisibles/modifiables par les rôles PostgREST via une policy. Elles semblent conçues pour un accès interne via fonctions contrôlées/service role. Ne pas ajouter une policy générique : cela pourrait exposer des alias de connexion ou des nonces anti-rejeu.

### Fonctions SECURITY DEFINER exécutables par authenticated (13)

Fonctions signalées par le linter:
- `approve_inventory_count`
- `complete_engineering_pm`
- `create_engineering_linked_spare_part_request`
- `create_spare_part_issue_request`
- `list_company_users_with_names`
- `list_engineering_assigned_staff`
- `list_spare_part_requester_scopes`
- `list_spare_part_requesters`
- `process_spare_part_request`
- `reserve_spare_part`
- `save_warehouse_configuration`
- `set_spare_part_physical_stock`
- `update_spare_part_reservation`

Contrôles vérifiés:
- Toutes ont un `search_path` fixé (généralement vide).
- Les fonctions métier de stock/Engineering vérifiées contrôlent l'identité, l'adhésion société, les permissions de module et/ou le périmètre entrepôt/équipement.
- `save_warehouse_configuration` vérifie `private.has_company_access(company_id, ['owner','admin'])`; cette fonction privée vérifie `auth.uid()` contre une adhésion active et le rôle.
- Les fonctions de lecture de personnel vérifient l'identité et l'accès société/module/scope avant de retourner des informations.

Conclusion: le linter détecte l'exposition de fonctions SECURITY DEFINER. Les contrôles applicatifs consultés sont présents, mais les tests JWT réels par rôle restent à faire. Ne pas révoquer globalement EXECUTE ni basculer ces fonctions en SECURITY INVOKER sans test complet des parcours UI/RPC.

À poursuivre: tests négatifs par rôle (anonyme, membre d'une autre société, membre sans permission, membre hors périmètre) sur chaque RPC, avec JWT de comptes de test. Les requêtes SQL d'administration ne simulent pas les claims JWT PostgREST et ne remplacent pas ces tests.

### Auth

- Le contrôle Supabase signale que la protection contre les mots de passe compromis est désactivée.
- Aucune modification Auth n'a été effectuée. À activer depuis Auth > Settings > Password Security après validation des exigences de politique de mot de passe et test du parcours d'inscription/réinitialisation.

## Vérification complémentaire des utilisateurs et permissions

Pour la société auditée:
- 124 lignes d'adhésion: 2 actives (`owner` et `technician`) et 122 inactives (3 `admin`, 1 `owner`, 1 `shift_leader`, 117 `technician`).
- 262 lignes de permissions de modules associées à 16 utilisateurs.
- 69 affectations de périmètre associées à 15 utilisateurs.
- Les permissions/affectations historiques des membres inactifs sont conservées; les contrôles `private.has_company_access` exigent une adhésion active.

## Migrations de durcissement appliquées le 2026-12-07

1. `20261207162345_optimize_legacy_scope_mapping_rls_auth_uid.sql`: les policies INSERT/UPDATE de `engineering_legacy_scope_mappings` utilisent désormais `(SELECT auth.uid())`. Les contrôles `has_company_access`, `created_by`/`updated_by` et la validation de l'existence du scope canonique sont conservés. Après migration, l'avertissement `auth_rls_initplan` sur ces deux policies a disparu du Security Advisor.
2. `20261207162437_enforce_product_scope_on_physical_stock_adjustment.sql`: `set_spare_part_physical_stock` exige `can_access_product(..., 'receive')` pour une augmentation et `can_access_product(..., 'issue')` pour une diminution, en plus des contrôles société, module et entrepôt.
3. `20261207163300_enforce_product_scope_inventory_issue.sql`: `approve_inventory_count` vérifie désormais l'autorisation d'inventaire sur chaque pièce du comptage; `process_spare_part_request` et `update_spare_part_reservation` exigent l'autorisation `issue` au niveau de la pièce, et non uniquement `view`, avant de créer une sortie de stock. Les contrôles société, statut, quantité, stock disponible et accès entrepôt sont conservés. Les fonctions n'ont pas été appelées pendant l'audit; la migration ne crée ni ne modifie aucun mouvement ou quantité existante.
4. `20261207163441_merge_project_insert_rls_policies.sql`: les deux policies permissives INSERT de `projects` ont été fusionnées en une seule policy. Le prédicat commun `created_by = (SELECT auth.uid())` est conservé et les trois branches d'autorisation sont réunies avec OR; le Security Advisor ne signale plus ce doublon.
5. `20261207165110_merge_warehouse_assignment_select_policies.sql`: les policies SELECT des tables `warehouse_service_assignments`, `warehouse_unit_assignments` et `warehouse_user_access` ont été fusionnées. Les conditions de lecture admin, accès entrepôt scoped et lecture de sa propre affectation sont conservées en OR. Les droits admin INSERT/UPDATE/DELETE ont été recréés séparément avec les mêmes contrôles `has_company_access(owner/admin)`. Vérification post-migration: une policy SELECT et une policy par opération d'écriture sur chacune des trois tables; aucun doublon permissif SELECT.
6. `20261207165213_add_missing_foreign_key_covering_indexes.sql`: ajout de 37 index couvrant les 37 clés étrangères listées par le Performance Advisor, après comparaison des colonnes et de l'ordre des clés avec les index existants. Vérification post-migration: les 37 clés étrangères sont couvertes; le linter ne signale plus `unindexed_foreign_keys`. Aucun index existant n'a été supprimé.

## Points restant à traiter

- Le Security Advisor signale toujours 13 fonctions `SECURITY DEFINER` exécutables par `authenticated`. Ne pas révoquer les droits sans vérifier chaque appel UI/RPC et les privilèges exacts.
- La protection contre les mots de passe compromis reste désactivée; elle doit être activée dans Auth > Settings > Password Security après tests.
- Aucun test RLS avec JWT de comptes de test n'a encore été effectué. Les deux membres actifs détectés (`owner` et `technician`) ne couvrent pas les rôles `manager`, `supervisor` et `warehouse`; créer des comptes de test dédiés dans un environnement de validation avant de certifier ces parcours.
- Le Performance Advisor signale 148 index non utilisés. Ne pas les supprimer automatiquement: les statistiques peuvent être récentes/incomplètes et certains index servent les contraintes, les écrans peu fréquents ou les futurs volumes. Examiner la période d'observation et les plans de requêtes avant toute suppression.

## Performance — état après correction

- Clés étrangères sans index couvrant: 37 initialement, **0 après correction**.
- Policies permissives multiples: 3 alertes initiales sur les tables d'affectation entrepôt, **0 après correction**. Le doublon INSERT sur `projects` avait déjà été résolu dans la migration précédente.
- Index non utilisés: 148 signalés après l'ajout des 37 index. Aucun index préexistant n'a été supprimé.
- Les index ajoutés couvrent exactement les colonnes FK, dans leur ordre déclaré; les 37 contrôles post-migration retournent `covered = true`.

## Décision de sécurité

Les deux tables sans policies restent fermées. Les doublons de policies permissives sur `projects` et les trois tables d'affectation entrepôt ont été supprimés en préservant les conditions OR et les opérations admin. Les 37 clés étrangères précédemment non indexées sont désormais couvertes. Les 13 RPC SECURITY DEFINER restent exposées à `authenticated`, mais les contrôles d'identité/société/module/scope des opérations de stock ont été renforcés. Les contrôles JWT réels et l'activation de la protection contre les mots de passe compromis restent en attente. Aucune quantité ni aucun mouvement de stock n'a été modifié par ces migrations.

## Références Supabase

- [RLS activé sans policy](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy)
- [Fonctions SECURITY DEFINER exécutables par authenticated](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable)
- [Clés étrangères sans index](https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys)
- [Policies permissives multiples](https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies)
- [Protection contre les mots de passe compromis](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)


## Revue détaillée des 13 fonctions SECURITY DEFINER — 2026-12-07

Contrôle SQL effectué sur les 13 signatures exactes signalées par le Security Advisor:
- `search_path` fixé à vide (`SET search_path TO ''`) pour les 13 fonctions.
- EXECUTE accordé à `authenticated` et `service_role`; aucun EXECUTE pour `anon` sur ces 13 signatures.
- Propriétaire: `postgres`.
- Aucun retrait de privilège n'a été effectué: les fonctions sont utilisées directement par le frontend et certaines sont appelées en chaîne.

### Parcours frontend retrouvés

- `complete_engineering_pm`: appelé depuis `src/EngineeringApp.tsx`; la fonction contrôle l'identité, la permission `engPm/edit`, le périmètre équipement, l'adhésion active et l'appartenance du technicien à l'effectif actif.
- `create_engineering_linked_spare_part_request`: appelé depuis `src/EngineeringApp.tsx` et `integrations/stock-pro/src/SpareParts.tsx`; le frontend transmet explicitement `p_requested_for_user_id = user.id`. Le wrapper vérifie le WO, l'équipement actif, la cohérence du site/unité/service et le scope `create`, puis crée la demande et le lien WO/demande dans la même transaction.
- `create_spare_part_issue_request`: appelé directement depuis `integrations/stock-pro/src/SpareParts.tsx`; impose l'adhésion active, la permission module `create`, le scope organisationnel, le demandeur égal à `auth.uid()`, la validation de l'unité, du produit et de l'entrepôt.
- `approve_inventory_count`: appelé depuis `integrations/stock-pro/src/StockOperations.tsx`; contrôle permission Inventaire `approve`, entrepôt `approve`, produit `inventory`, statut draft et verrouille les lignes/produits avant les mouvements d'ajustement.
- `process_spare_part_request`: appelé depuis `integrations/stock-pro/src/SpareParts.tsx`; sépare les droits `approve` et `issue`; l'émission contrôle chaque ligne, quantité, entrepôt et permission produit `issue`.
- `set_spare_part_physical_stock`: appelé depuis `integrations/stock-pro/src/SpareParts.tsx`; contrôle entreprise, article actif, magasin, emplacement, puis permission de réception ou sortie sur module, entrepôt et produit avant d'écrire un mouvement.
- `reserve_spare_part`: appelé depuis `integrations/stock-pro/src/SpareParts.tsx`; contrôle adhésion, module `create`, entrepôt `create`, visibilité produit, quantité disponible après réservations; verrouille le produit pendant le contrôle et l'insertion.
- `update_spare_part_reservation`: appelé depuis `integrations/stock-pro/src/SpareParts.tsx`; contrôle adhésion, action autorisée, module `issue`, entrepôt `issue`, produit `issue`, statut réservé et stock physique avant la sortie.
- `save_warehouse_configuration`: appelé depuis `integrations/stock-pro/src/App.tsx`; réservé aux membres actifs `owner/admin`; valide que l'entrepôt, services, unités et utilisateurs appartiennent à la société avant de remplacer les affectations de cet entrepôt.
- `list_company_users_with_names`: appelé depuis `integrations/stock-pro/src/App.tsx`; exige un membre actif et limite les rôles et membres visibles selon le rôle et les scopes d'équipe du demandeur.
- `list_engineering_assigned_staff`: appelé depuis `src/EngineeringApp.tsx` pour les profils non-management; exige une adhésion active, une permission de lecture Engineering et un scope actif, puis filtre les unités/services/sites/départements par les droits du demandeur.
- `list_spare_part_requester_scopes`: exige une adhésion active; retourne les scopes propres au demandeur ou ceux d'un owner/admin.
- `list_spare_part_requesters`: exige une adhésion active; limite les demandeurs visibles aux participants des demandes que le demandeur peut consulter.

### Conclusion de cette revue

Aucun accès anonyme n'est accordé sur les 13 RPC. Les contrôles de société, module, entrepôt et périmètre sont présents dans les fonctions métier examinées. Les appels frontend critiques ont été retrouvés; les fonctions de lecture restent limitées par l'identité, l'adhésion et les scopes. La présence du privilège `authenticated EXECUTE` reste nécessaire pour les appels PostgREST actuellement utilisés.

Cette revue statique ne remplace pas les tests JWT/PostgREST positifs et négatifs. Aucun compte utilisateur, token, permission ou mouvement de stock n'a été créé ou modifié pendant cette revue. Les tests multi-rôles doivent être exécutés dans un environnement de validation avec des comptes dédiés.


## Contrôle de suivi après CI — 2026-12-07

### CI / build
- Commit audité: `b2ecc7af49caac900ea98c097f60b2c49adae588`.
- GitHub Actions `Preview build`: terminé avec succès.
- GitHub Actions `Verify SOPHAL GMAO`: terminé avec succès.
- Aucun changement frontend n'a été introduit par les migrations/documentations de sécurité récentes; aucun nouveau déploiement Cloudflare n'était requis pour ces seuls changements SQL/docs.

### Vérification RLS et privilèges de tables
- Tables du schéma `public`: 67.
- Tables avec RLS activé: 67/67.
- Tables RLS sans policy: 2/67, les deux tables internes déjà identifiées (`account_login_aliases`, `engineering_equipment_sync_nonces)); elles restent volontairement fermées.
- Grants directs de table au rôle `anon`: 0 ligne sur 0 table.
- Grants directs au rôle `authenticated`: présents sur les tables de l'application et restent soumis aux policies RLS. Cette vérification des grants ne remplace pas les tests JWT.

### Revue des index « unused »
- Statistiques PostgreSQL observées depuis le redémarrage du serveur le 2026-12-04 13:56 UTC.
- Index public: 358 au total; 200 sans scan dans cette fenêtre d'observation.
- Parmi ces 200: 52 index uniques/contraintes et 148 index non uniques signalés par l'Advisor.
- Taille cumulée des 200 index sans scan: environ 2,4 MiB.
- Les 37 index couvrant les clés étrangères ont été ajoutés le 2026-12-07, après le début de la fenêtre statistique; leur absence de scan ne prouve donc pas qu'ils sont inutiles.
- Décision: aucun index supprimé. Une période d'observation plus longue et une analyse des plans de requêtes/contraintes sont nécessaires avant tout retrait.

### Health Advisor
- Contrôles Health: complets, aucun problème signalé au moment de la vérification.
- Security Advisor conserve les 13 avertissements SECURITY DEFINER (usage frontend documenté), les 2 INFO RLS sans policy (tables internes fermées) et l'avertissement Auth sur la protection contre les mots de passe compromis désactivée.
- Performance Advisor ne signale plus de clé étrangère non indexée ni de policy permissive multiple.

### Limites opérationnelles restantes
- Le connecteur disponible ne permet pas de modifier la configuration Auth « leaked password protection »; elle reste à activer dans le Dashboard Supabase > Authentication > Settings > Password Security après test du parcours d'inscription et de réinitialisation.
- Les tests JWT réels multi-rôles et inter-sociétés nécessitent des comptes de test autorisés et des tokens dédiés. Aucun utilisateur de production n'a été créé ni modifié.
- Aucun changement de données métier, stock, mouvement, permission ou adhésion n'a été réalisé pendant ce contrôle de suivi.
