# Audit sécurité Supabase — SOPHAL GMAO
Date: 2026-12-07
Projet Supabase: `hjuidamnavreywfguhww`
Périmètre: schéma public, fonctions exposées RPC, contrôles Supabase Security Advisor.

## Résumé exécutif

Audit initial en lecture seule, suivi de quatre migrations ciblées et vérifiées. Aucune quantité de stock, aucun mouvement, aucune adhésion utilisateur et aucune permission de module n'ont été modifiés.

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

Pour la société auditée (`496c6d2b-df22-4859-af96-48196b0a39c3`):
- 124 lignes d'adhésion: 2 actives (`owner` et `technician`) et 122 inactives (3 `admin`, 1 `owner`, 1 `shift_leader`, 117 `technician`).
- 262 lignes de permissions de modules associées à 16 utilisateurs.
- 69 affectations de périmètre associées à 15 utilisateurs.
- Les permissions/affectations historiques des membres inactifs sont conservées; les contrôles `private.has_company_access` exigent une adhésion active.

## Migrations de durcissement appliquées le 2026-12-07

1. `20261207162345_optimize_legacy_scope_mapping_rls_auth_uid.sql`: les policies INSERT/UPDATE de `engineering_legacy_scope_mappings` utilisent désormais `(SELECT auth.uid())`. Les contrôles `has_company_access`, `created_by`/`updated_by` et la validation de l'existence du scope canonique sont conservés. Après migration, l'avertissement `auth_rls_initplan` sur ces deux policies a disparu du Security Advisor.
2. `20261207162437_enforce_product_scope_on_physical_stock_adjustment.sql`: `set_spare_part_physical_stock` exige `can_access_product(..., 'receive')` pour une augmentation et `can_access_product(..., 'issue')` pour une diminution, en plus des contrôles société, module et entrepôt.
3. `20261207163300_enforce_product_scope_inventory_issue.sql`: `approve_inventory_count` vérifie désormais l'autorisation d'inventaire sur chaque pièce du comptage; `process_spare_part_request` et `update_spare_part_reservation` exigent l'autorisation `issue` au niveau de la pièce, et non uniquement `view`, avant de créer une sortie de stock. Les contrôles société, statut, quantité, stock disponible et accès entrepôt sont conservés. Les fonctions n'ont pas été appelées pendant l'audit; la migration ne crée ni ne modifie aucun mouvement ou quantité existante.

4. `20261207163441_merge_project_insert_rls_policies.sql`: les deux policies permissives INSERT de `projects` ont été fusionnées en une seule policy. Le prédicat commun `created_by = (SELECT auth.uid())` est conservé et les trois branches d'autorisation sont réunies avec OR; le Security Advisor ne signale plus ce doublon. Vérification post-migration: une seule policy INSERT `projects_insert_authorized_scope` est active.

## Points restant à traiter

- Le Security Advisor signale toujours 13 fonctions `SECURITY DEFINER` exécutables par `authenticated`. Ne pas révoquer les droits sans vérifier chaque appel UI/RPC et les privilèges exacts.
- La protection contre les mots de passe compromis reste désactivée; elle doit être activée dans Auth > Settings > Password Security après tests.
- Trois alertes de policies permissives multiples restent sur les tables d'affectation entrepôt; leur fusion exige de préserver les règles OR et les opérations admin ALL.
- Les 37 clés étrangères signalées sans index couvrant nécessitent une comparaison avec les index existants et les requêtes réelles avant toute création.
- Aucun test RLS avec JWT de comptes de test n'a encore été effectué. Les deux membres actifs détectés (`owner` et `technician`) ne couvrent pas les rôles `manager`, `supervisor` et `warehouse`; créer des comptes de test dédiés dans un environnement de validation avant de certifier ces parcours.

## Performance — clés étrangères

Le linter signale 37 clés étrangères sans index couvrant, ainsi que des policies permissives multiples sur:
- `projects` INSERT
- `warehouse_service_assignments` SELECT
- `warehouse_unit_assignments` SELECT
- `warehouse_user_access` SELECT

Le doublon `projects` INSERT a été résolu par une policy unique `projects_insert_authorized_scope` après vérification des deux expressions initiales.

Les policies multiples ne sont pas automatiquement un défaut de sécurité : leur fusion exige de préserver exactement la logique OR existante. Les index FK doivent être évalués avec les index composites déjà présents et le volume réel avant création. Aucun index n'a été ajouté ni supprimé.

## Décision de sécurité

Les deux tables sans policies restent fermées. Le doublon de policies INSERT sur `projects` a été supprimé en préservant la logique OR; trois alertes de policies SELECT sur les tables d'affectation entrepôt restent à examiner. Les RPC `SECURITY DEFINER` restent exposées à `authenticated`, mais leurs contrôles d'identité/société/module/scope sont renforcés sur les opérations de stock décrites ci-dessus. Les contrôles JWT réels restent en attente. Aucune quantité ni aucun mouvement de stock n'a été modifié par les migrations.

## Références Supabase

- [RLS activé sans policy](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy)
- [Fonctions SECURITY DEFINER exécutables par authenticated](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable)
- [Clés étrangères sans index](https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys)
- [Protection contre les mots de passe compromis](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)
