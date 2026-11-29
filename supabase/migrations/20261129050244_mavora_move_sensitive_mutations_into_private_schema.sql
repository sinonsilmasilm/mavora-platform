-- Keep only SECURITY INVOKER wrappers in the exposed public API schema.
-- Move privileged mutation implementations into the non-exposed private schema.
do $migration$
declare definition text;
begin
 select pg_get_functiondef('public.create_store_order(uuid,jsonb,uuid,numeric,text)'::regprocedure) into definition;
 definition:=replace(definition,'FUNCTION public.create_store_order','FUNCTION private.create_store_order_impl');
 execute definition;
 select pg_get_functiondef('public.create_store_product(uuid,text,numeric,integer,text,text)'::regprocedure) into definition;
 definition:=replace(definition,'FUNCTION public.create_store_product','FUNCTION private.create_store_product_impl');
 execute definition;
 select pg_get_functiondef('public.adjust_store_inventory(uuid,uuid,integer,text,text)'::regprocedure) into definition;
 definition:=replace(definition,'FUNCTION public.adjust_store_inventory','FUNCTION private.adjust_store_inventory_impl');
 execute definition;
 select pg_get_functiondef('public.update_store_order_status(uuid,uuid,text)'::regprocedure) into definition;
 definition:=replace(definition,'FUNCTION public.update_store_order_status','FUNCTION private.update_store_order_status_impl');
 execute definition;
end
$migration$;

create or replace function public.create_store_order(target_store uuid,requested_items jsonb,target_customer uuid default null,shipping_amount numeric default 0,customer_message text default null)
returns jsonb language sql security invoker set search_path=''
as $function$ select private.create_store_order_impl($1,$2,$3,$4,$5) $function$;
create or replace function public.create_store_product(target_store uuid,product_name text,product_sale_price numeric,initial_stock integer default 0,product_description text default '',product_sku text default null)
returns jsonb language sql security invoker set search_path=''
as $function$ select private.create_store_product_impl($1,$2,$3,$4,$5,$6) $function$;
create or replace function public.adjust_store_inventory(target_store uuid,target_product uuid,quantity_delta integer,movement_kind text default 'adjustment',movement_note text default null)
returns jsonb language sql security invoker set search_path=''
as $function$ select private.adjust_store_inventory_impl($1,$2,$3,$4,$5) $function$;
create or replace function public.update_store_order_status(target_store uuid,target_order uuid,new_status text)
returns jsonb language sql security invoker set search_path=''
as $function$ select private.update_store_order_status_impl($1,$2,$3) $function$;

grant usage on schema private to authenticated;
revoke all on function private.create_store_order_impl(uuid,jsonb,uuid,numeric,text) from public,anon;
revoke all on function private.create_store_product_impl(uuid,text,numeric,integer,text,text) from public,anon;
revoke all on function private.adjust_store_inventory_impl(uuid,uuid,integer,text,text) from public,anon;
revoke all on function private.update_store_order_status_impl(uuid,uuid,text) from public,anon;
grant execute on function private.create_store_order_impl(uuid,jsonb,uuid,numeric,text) to authenticated;
grant execute on function private.create_store_product_impl(uuid,text,numeric,integer,text,text) to authenticated;
grant execute on function private.adjust_store_inventory_impl(uuid,uuid,integer,text,text) to authenticated;
grant execute on function private.update_store_order_status_impl(uuid,uuid,text) to authenticated;

revoke all on function public.create_store_order(uuid,jsonb,uuid,numeric,text) from public,anon;
revoke all on function public.create_store_product(uuid,text,numeric,integer,text,text) from public,anon;
revoke all on function public.adjust_store_inventory(uuid,uuid,integer,text,text) from public,anon;
revoke all on function public.update_store_order_status(uuid,uuid,text) from public,anon;
grant execute on function public.create_store_order(uuid,jsonb,uuid,numeric,text) to authenticated;
grant execute on function public.create_store_product(uuid,text,numeric,integer,text,text) to authenticated;
grant execute on function public.adjust_store_inventory(uuid,uuid,integer,text,text) to authenticated;
grant execute on function public.update_store_order_status(uuid,uuid,text) to authenticated;
