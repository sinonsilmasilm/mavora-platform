-- Do not give future public tables broad authenticated privileges by default.
revoke insert, update, delete on public.plan_catalog from authenticated;
alter default privileges for role postgres in schema public
  revoke all privileges on tables from authenticated;
