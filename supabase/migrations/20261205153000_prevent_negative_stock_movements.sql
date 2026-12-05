-- Prevent negative stock from any direct or RPC-based outgoing movement.
-- Locking the product row serializes concurrent withdrawals for the same product.
create or replace function private.enforce_nonnegative_stock_movement()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_available numeric;
  v_exclude_id uuid := null;
begin
  if new.quantity is null or new.quantity <= 0 then
    raise exception 'Quantité de mouvement invalide'
      using errcode = '22023';
  end if;

  if new.movement_type in (
    'sale',
    'return_out',
    'transfer_out',
    'adjustment_out'
  ) then
    perform 1
    from public.products p
    where p.id = new.product_id
      and p.company_id = new.company_id
      and p.is_active
    for update;

    if not found then
      raise exception 'Article introuvable ou inactif'
        using errcode = '23503';
    end if;

    if tg_op = 'UPDATE' then
      v_exclude_id := old.id;
    end if;

    select coalesce(sum(
      case
        when sm.movement_type in (
          'opening','purchase','return_in','transfer_in','adjustment_in'
        ) then sm.quantity
        when sm.movement_type in (
          'sale','return_out','transfer_out','adjustment_out'
        ) then -sm.quantity
        else 0
      end
    ), 0)
    into v_available
    from public.stock_movements sm
    where sm.company_id = new.company_id
      and sm.product_id = new.product_id
      and sm.warehouse_id = new.warehouse_id
      and sm.id is distinct from v_exclude_id;

    if new.quantity > v_available then
      raise exception 'Stock insuffisant : disponible %, demandé %',
        v_available, new.quantity
        using errcode = '23514';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists stock_movements_prevent_negative
  on public.stock_movements;

drop trigger if exists trg_guard_nonnegative_stock_movement
  on public.stock_movements;

create trigger trg_guard_nonnegative_stock_movement
before insert or update of company_id, product_id, warehouse_id, movement_type, quantity
on public.stock_movements
for each row
execute function private.enforce_nonnegative_stock_movement();
