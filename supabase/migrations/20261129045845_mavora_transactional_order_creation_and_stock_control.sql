create or replace function public.create_store_order(
  target_store uuid,
  requested_items jsonb,
  target_customer uuid default null,
  shipping_amount numeric default 0,
  customer_message text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  actor uuid := auth.uid();
  line jsonb;
  product_row record;
  requested_product uuid;
  requested_qty integer;
  subtotal_amount numeric(12,2) := 0;
  shipping_value numeric(12,2) := coalesce(shipping_amount,0);
  created_order_id uuid;
  generated_number text;
  item_count integer := 0;
begin
  if actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
  if target_store is null or not private.has_store_role(target_store,array['owner','admin','staff']) then
    raise exception 'Store access denied' using errcode='42501';
  end if;
  if jsonb_typeof(requested_items) <> 'array' or jsonb_array_length(requested_items) < 1 or jsonb_array_length(requested_items) > 50 then
    raise exception 'Order must contain between 1 and 50 items' using errcode='22023';
  end if;
  if shipping_value < 0 or shipping_value > 1000000 then raise exception 'Invalid shipping amount' using errcode='22023'; end if;
  if customer_message is not null and char_length(customer_message) > 1000 then raise exception 'Customer note is too long' using errcode='22023'; end if;
  if target_customer is not null and not exists(select 1 from public.customers c where c.id=target_customer and c.store_id=target_store) then
    raise exception 'Customer does not belong to this store' using errcode='22023';
  end if;
  generated_number := 'MV-' || to_char(clock_timestamp() at time zone 'UTC','YYYYMMDD') || '-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  insert into public.orders(store_id,customer_id,order_number,status,currency_code,subtotal,discount_total,shipping_total,total,customer_note,created_by)
  values(target_store,target_customer,generated_number,'pending','MAD',0,0,shipping_value,shipping_value,customer_message,actor)
  returning id into created_order_id;
  for line in select value from jsonb_array_elements(requested_items)
  loop
    if jsonb_typeof(line) <> 'object'
       or coalesce(line->>'product_id','') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
       or coalesce(line->>'quantity','') !~ '^[0-9]{1,5}$' then
      raise exception 'Invalid order item' using errcode='22023';
    end if;
    requested_product := (line->>'product_id')::uuid;
    requested_qty := (line->>'quantity')::integer;
    if requested_qty < 1 or requested_qty > 10000 then raise exception 'Invalid item quantity' using errcode='22023'; end if;
    select p.id,p.name,p.sku,p.sale_price,p.currency_code,p.stock_quantity,p.is_active
      into product_row from public.products p
     where p.id=requested_product and p.store_id=target_store for update;
    if not found or not product_row.is_active then raise exception 'Product not found or inactive' using errcode='22023'; end if;
    if product_row.currency_code <> 'MAD' then raise exception 'Mixed currency order is not supported' using errcode='22023'; end if;
    if product_row.stock_quantity < requested_qty then raise exception 'Insufficient stock for product %', product_row.name using errcode='22023'; end if;
    insert into public.order_items(store_id,order_id,product_id,product_name_snapshot,sku_snapshot,quantity,unit_price,line_total)
    values(target_store,created_order_id,product_row.id,product_row.name,product_row.sku,requested_qty,product_row.sale_price,round(product_row.sale_price*requested_qty,2));
    update public.products set stock_quantity=stock_quantity-requested_qty,updated_at=now() where id=product_row.id and store_id=target_store;
    insert into public.inventory_movements(store_id,product_id,movement_type,quantity_delta,note,actor_user_id)
    values(target_store,product_row.id,'sale',-requested_qty,'Order ' || generated_number,actor);
    subtotal_amount := subtotal_amount + round(product_row.sale_price*requested_qty,2);
    item_count := item_count + 1;
  end loop;
  update public.orders set subtotal=subtotal_amount,total=subtotal_amount+shipping_value,updated_at=now() where id=created_order_id;
  insert into public.audit_logs(store_id,actor_user_id,action,entity_type,entity_id,details)
  values(target_store,actor,'order.created','order',created_order_id,jsonb_build_object('order_number',generated_number,'item_count',item_count,'total',subtotal_amount+shipping_value));
  return jsonb_build_object('order_id',created_order_id,'order_number',generated_number,'subtotal',subtotal_amount,'shipping_total',shipping_value,'total',subtotal_amount+shipping_value,'items_count',item_count);
end
$function$;
revoke all on function public.create_store_order(uuid,jsonb,uuid,numeric,text) from public,anon;
grant execute on function public.create_store_order(uuid,jsonb,uuid,numeric,text) to authenticated;
