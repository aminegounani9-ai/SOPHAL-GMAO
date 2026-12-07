# Audit sécurité Supabase — SOPHAL GMAO
Date: 2026-12-07
Projet Supabase: `hjuidamnavreywfguhww`
Périmètre: schéma public, fonctions exposées RPC, contrôles Supabase Security Advisor.

## Résumé exécutif

Audit en lecture seule. Aucune donnée, permission, policy, fonction ou configuration Auth n'a été modifiée pendant cet audit.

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

Conclusion: le linter détecte l'exposition de fonctions SECURITY DEFINER, mais les contrôles applicatifs consultés sont présents. Ne pas révoquer globalement EXECUTE ni basculer ces fonctions en SECURITY INVOKER sans test complet des parcours UI/RPC : cela casserait les opérations qui s'appuient sur ces fonctions.

À poursuivre: tests négatifs par rôle (anonyme, membre d'une autre société, membre sans permission, membre hors périmètre) sur chaque RPC, en environnement de test avant toute modification de privilèges.

### Auth

- Le contrôle Supabase signale que la protection contre les mots de passe compromis est désactivée.
- Aucune modification Auth n'a été effectuée. À activer depuis Auth > Settings > Password Security après validation des exigences de politique de mot de passe et test du parcours d'inscription/réinitialisation.

## Performance — clés étrangères

Le linter signale 37 clés étrangères sans index couvrant, ainsi que des policies permissives multiples sur:
- `projects` INSERT
- `warehouse_service_assignments` SELECT
- `warehouse_unit_assignments` SELECT
- `warehouse_user_access` SELECT

Les policies multiples ne sont pas automatiquement un défaut de sécurité : leur fusion exige de préserver exactement la logique OR existante. Les index FK doivent être évalués avec les index composites déjà présents et le volume réel avant création. Aucun index n'a été ajouté ni supprimé.

## Décision de sécurité

Aucune modification automatique appliquée. Les deux tables sans policies restent fermées, les RPC restent accessibles selon leurs contrôles actuels, et aucune donnée historique ou quantité de stock n'a été touchée.

## Références Supabase

- [RLS activé sans policy](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy)
- [Fonctions SECURITY DEFINER exécutables par authenticated](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable)
- [Clés étrangères sans index](https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys)
- [Protection contre les mots de passe compromis](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection)
