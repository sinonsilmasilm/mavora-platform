-- Limit profile edits to the display name.
revoke update on table public.profiles from authenticated;
grant update(display_name) on table public.profiles to authenticated;

-- Protect immutable store ownership and restrict direct store edits to safe settings.
revoke update on table public.stores from authenticated;
grant update(name,slug,country_code,currency_code,timezone)
on table public.stores to authenticated;

-- Membership and role changes must be performed by a future audited invitation RPC.
revoke insert,update,delete on table public.store_members from authenticated;

-- Support ticket/message state and authorship are backend-managed.
revoke insert,update,delete on table public.support_tickets from authenticated;
revoke insert,update,delete on table public.support_messages from authenticated;
grant select on table public.support_tickets,public.support_messages to authenticated;
