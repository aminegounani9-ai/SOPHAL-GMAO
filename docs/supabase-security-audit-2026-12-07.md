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
5. `20261207170000_merge_warehouse_assignment_select_policies.sql`: les policies SELECT des tables `warehouse_service_assignments`, `warehouse_unit_assignments` et `warehouse_user_access` ont été fusionnées. Les conditions de lecture admin, accès entrepôt scoped et lecture de sa propre affectation sont conservées en OR. Les droits admin INSERT/UPDATE/DELETE ont été recréés séparément avec les mêmes contrôles `has_company_access(owner/admin)`. Vérification post-migration: une policy SELECT et une policy par opération d'écriture sur chacune des trois tables; aucun doublon permissif SELECT.
6. `20261207171000_add_missing_foreign_key_covering_indexes.sql`: ajout de 37 index couvrant les 37 clés étrangères listées par le Performance Advisor, après comparaison des colonnes et de l'ordre des clés avec les index existants. Vérification post-migration: les 37 clés étrangères sont couvertes; le linter ne signale plus `unindexed_foreign_keys`. Aucun index existant n'a été supprimé.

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
