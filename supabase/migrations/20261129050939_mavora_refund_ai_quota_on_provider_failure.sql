create or replace function public.refund_ai_reply(target_store uuid)
returns void
language plpgsql
security definer
set search_path=''
as $function$
declare current_month date:=date_trunc('month',now() at time zone 'UTC')::date;
begin
 if target_store is null then return; end if;
 update public.ai_usage_monthly
 set replies_used=greatest(replies_used-1,0),updated_at=now()
 where store_id=target_store and usage_month=current_month and replies_used>0;
end
$function$;
revoke all on function public.refund_ai_reply(uuid) from public,anon,authenticated;
grant execute on function public.refund_ai_reply(uuid) to service_role;
