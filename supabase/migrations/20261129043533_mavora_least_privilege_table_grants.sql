-- Least-privilege grants for existing MAVORA public tables.
-- RLS policies remain the row-level authorization boundary.
revoke truncate, references, trigger on all tables in schema public from anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;

revoke all privileges on public.billing_events from anon, authenticated;
revoke all privileges on public.backup_runs from anon, authenticated;
revoke all privileges on public.audit_logs from anon, authenticated;
revoke all privileges on public.ai_usage_daily from anon, authenticated;
revoke all privileges on public.ai_usage_monthly from anon, authenticated;
revoke all privileges on public.subscriptions from anon, authenticated;

grant select on public.audit_logs to authenticated;
grant select on public.backup_runs to authenticated;
grant select on public.ai_usage_daily to authenticated;
grant select on public.ai_usage_monthly to authenticated;
grant select on public.subscriptions to authenticated;
grant select on public.plan_catalog to anon, authenticated;

alter default privileges for role postgres in schema public
  revoke truncate, references, trigger on tables from anon, authenticated;
alter default privileges for role postgres in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges for role postgres in schema public
  grant select on tables to anon;
