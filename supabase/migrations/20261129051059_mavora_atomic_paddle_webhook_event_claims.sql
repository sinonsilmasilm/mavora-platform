alter table public.billing_events
 add column if not exists processing_started_at timestamptz;

create or replace function public.claim_paddle_event(target_event_id text)
returns uuid
language plpgsql
security definer
set search_path=''
as $function$
declare claimed_id uuid;
begin
 if target_event_id is null or char_length(target_event_id) not between 1 and 255 then
  raise exception 'Invalid event id' using errcode='22023';
 end if;
 update public.billing_events
 set processing_started_at=now(),processing_error='processing'
 where provider='paddle'
   and provider_event_id=target_event_id
   and processed_at is null
   and (processing_started_at is null or processing_started_at < now()-interval '2 minutes')
 returning id into claimed_id;
 return claimed_id;
end
$function$;
revoke all on function public.claim_paddle_event(text) from public,anon,authenticated;
grant execute on function public.claim_paddle_event(text) to service_role;
