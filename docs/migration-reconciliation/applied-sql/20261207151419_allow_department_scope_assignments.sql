ALTER TABLE public.user_scope_assignments
  DROP CONSTRAINT IF EXISTS user_scope_assignments_scope_type_check;
ALTER TABLE public.user_scope_assignments
  ADD CONSTRAINT user_scope_assignments_scope_type_check
  CHECK (scope_type = ANY (ARRAY[
    'management','site','service','department','unit','warehouse','equipment'
  ]::text[]));
