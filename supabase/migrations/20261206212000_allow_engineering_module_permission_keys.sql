alter table public.user_module_permissions
  drop constraint if exists user_module_permissions_module_key_check;

alter table public.user_module_permissions
  add constraint user_module_permissions_module_key_check
  check (module_key = any (array[
    'dashboard','spareParts','equipment','requests','stock','warehouses',
    'locations','transfers','inventory','reports','organization','users',
    'settings','products','categories','customers','purchases','sales',
    'returns','expenses','payments','projects',
    'engDashboard','engSettings','engBreakdowns','engBreakdownList',
    'engStats','engPm','engOperating','engParts','engRequests','engSop'
  ]::text[]));
