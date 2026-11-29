-- Prevent authenticated users from transferring store ownership by directly
-- updating stores.owner_user_id. A verified backend transfer flow can use service_role.
create or replace function private.prevent_store_owner_transfer()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.owner_user_id is distinct from old.owner_user_id
     and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Store ownership changes must use the verified ownership transfer process'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_prevent_store_owner_transfer on public.stores;
create trigger trg_prevent_store_owner_transfer
before update of owner_user_id on public.stores
for each row execute function private.prevent_store_owner_transfer();

-- Harden SECURITY DEFINER RLS helpers against search_path object-shadowing.
create or replace function private.has_store_role(target_store uuid, allowed_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1 from public.store_members m
    where m.store_id = target_store
      and m.user_id = auth.uid()
      and m.role = any(allowed_roles)
  )
$function$;

create or replace function private.is_store_member(target_store uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1 from public.store_members m
    where m.store_id = target_store
      and m.user_id = auth.uid()
  )
$function$;

revoke all on function private.prevent_store_owner_transfer() from public, anon, authenticated;
revoke all on function private.has_store_role(uuid, text[]) from public, anon;
revoke all on function private.is_store_member(uuid) from public, anon;
grant execute on function private.has_store_role(uuid, text[]) to authenticated;
grant execute on function private.is_store_member(uuid) to authenticated;
