/**
 * Fetch every row visible to the current Supabase session in bounded pages.
 * This removes application-side total row caps while keeping each HTTP response
 * small and preserving Supabase RLS, filters, ordering and tenant predicates.
 */
export async function fetchAllRows<T = any>(
  queryFactory: () => any,
  pageSize = 500
): Promise<{ data: T[] | null; error: any }> {
  const rows: T[] = [];
  for (let from = 0; ; from += pageSize) {
    const { data, error } = await queryFactory().range(from, from + pageSize - 1);
    if (error) return { data: null, error };
    const page = (data ?? []) as T[];
    rows.push(...page);
    if (page.length < pageSize) break;
  }
  return { data: rows, error: null };
}
