-- Harden SECURITY DEFINER routines against search_path shadowing.
create or replace function public.add_store_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.store_members(store_id,user_id,role)
  values(new.id,new.owner_user_id,'owner')
  on conflict (store_id,user_id) do nothing;
  return new;
end
$function$;

create or replace function public.consume_ai_reply(target_store uuid, quota integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  current_month date := date_trunc('month',now() at time zone 'UTC')::date;
  used integer;
begin
  if quota <= 0 or target_store is null then return false; end if;
  insert into public.ai_usage_monthly(store_id,usage_month,replies_used)
  values(target_store,current_month,0)
  on conflict(store_id,usage_month) do nothing;

  update public.ai_usage_monthly
     set replies_used=replies_used+1,updated_at=now()
   where store_id=target_store
     and usage_month=current_month
     and replies_used < quota
   returning replies_used into used;

  return found;
end
$function$;

revoke all on function public.add_store_owner() from public, anon, authenticated;
revoke all on function public.consume_ai_reply(uuid, integer) from public, anon, authenticated;
grant execute on function public.consume_ai_reply(uuid, integer) to service_role;
