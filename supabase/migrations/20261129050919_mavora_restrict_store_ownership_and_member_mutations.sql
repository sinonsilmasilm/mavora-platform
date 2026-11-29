-- Keep store ownership immutable through the public client API.
revoke update on table public.stores from authenticated;
grant update(name,slug,country_code,currency_code,timezone)
on table public.stores to authenticated;

-- Store membership and role changes require a trusted invitation workflow.
revoke insert,update,delete on table public.store_members from authenticated;
