-- Anonymous users may only read published plan catalog rows.
revoke all privileges on all tables in schema public from anon;
grant select on public.plan_catalog to anon;
alter default privileges for role postgres in schema public
  revoke all privileges on tables from anon;
