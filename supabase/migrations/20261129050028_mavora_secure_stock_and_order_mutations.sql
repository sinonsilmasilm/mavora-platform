-- Direct order totals, order items and stock ledger writes are forbidden to clients.
revoke insert, update, delete on table public.orders from authenticated;
revoke insert, update, delete on table public.order_items from authenticated;
revoke insert, update, delete on table public.inventory_movements from authenticated;
revoke insert, delete on table public.products from authenticated;
revoke update on table public.products from authenticated;
grant select on table public.orders,public.order_items,public.inventory_movements,public.products to authenticated;
grant update(name,sku,barcode,description,category,cost_price,sale_price,currency_code,low_stock_threshold,image_path,is_active)
on table public.products to authenticated;

create or replace function public.create_store_product(
 target_store uuid, product_name text, product_sale_price numeric,
 initial_stock integer default 0, product_description text default '',
 product_sku text default null
)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare actor uuid:=auth.uid(); new_id uuid;
begin
 if actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
 if target_store is null or not private.has_store_role(target_store,array['owner','admin','staff']) then raise exception 'Store access denied' using errcode='42501'; end if;
 if product_name is null or char_length(btrim(product_name)) not between 1 and 180 then raise exception 'Invalid product name' using errcode='22023'; end if;
 if product_sale_price is null or product_sale_price<0 or product_sale_price>999999999 then raise exception 'Invalid sale price' using errcode='22023'; end if;
 if initial_stock is null or initial_stock<0 or initial_stock>10000000 then raise exception 'Invalid initial stock' using errcode='22023'; end if;
 if char_length(coalesce(product_description,''))>1000 or char_length(coalesce(product_sku,''))>100 then raise exception 'Product details too long' using errcode='22023'; end if;
 insert into public.products(store_id,name,sale_price,stock_quantity,description,currency_code,created_by,sku)
 values(target_store,btrim(product_name),product_sale_price,initial_stock,coalesce(product_description,''),'MAD',actor,nullif(btrim(product_sku),''))
 returning id into new_id;
 if initial_stock>0 then
  insert into public.inventory_movements(store_id,product_id,movement_type,quantity_delta,note,actor_user_id)
  values(target_store,new_id,'opening',initial_stock,'Initial stock',actor);
 end if;
 insert into public.audit_logs(store_id,actor_user_id,action,entity_type,entity_id,details)
 values(target_store,actor,'product.created','product',new_id,jsonb_build_object('name',btrim(product_name),'initial_stock',initial_stock));
 return jsonb_build_object('product_id',new_id);
end
$function$;

create or replace function public.adjust_store_inventory(
 target_store uuid,target_product uuid,quantity_delta integer,
 movement_kind text default 'adjustment',movement_note text default null
)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare actor uuid:=auth.uid(); current_stock integer; next_stock integer;
begin
 if actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
 if target_store is null or not private.has_store_role(target_store,array['owner','admin','staff']) then raise exception 'Store access denied' using errcode='42501'; end if;
 if quantity_delta is null or quantity_delta=0 or abs(quantity_delta)>1000000 then raise exception 'Invalid quantity adjustment' using errcode='22023'; end if;
 if movement_kind not in ('purchase','return','adjustment','damage','opening') then raise exception 'Invalid movement type' using errcode='22023'; end if;
 if char_length(coalesce(movement_note,''))>500 then raise exception 'Movement note too long' using errcode='22023'; end if;
 if movement_kind in ('purchase','return','opening') and quantity_delta<0 then raise exception 'This movement type must add stock' using errcode='22023'; end if;
 if movement_kind='damage' and quantity_delta>0 then raise exception 'Damage must reduce stock' using errcode='22023'; end if;
 select stock_quantity into current_stock from public.products where id=target_product and store_id=target_store and is_active=true for update;
 if not found then raise exception 'Product not found or inactive' using errcode='22023'; end if;
 next_stock:=current_stock+quantity_delta;
 if next_stock<0 then raise exception 'Stock cannot become negative' using errcode='22023'; end if;
 update public.products set stock_quantity=next_stock,updated_at=now() where id=target_product and store_id=target_store;
 insert into public.inventory_movements(store_id,product_id,movement_type,quantity_delta,note,actor_user_id)
 values(target_store,target_product,movement_kind,quantity_delta,nullif(btrim(movement_note),''),actor);
 insert into public.audit_logs(store_id,actor_user_id,action,entity_type,entity_id,details)
 values(target_store,actor,'inventory.adjusted','product',target_product,jsonb_build_object('delta',quantity_delta,'stock_after',next_stock,'movement_type',movement_kind));
 return jsonb_build_object('stock_quantity',next_stock);
end
$function$;

create or replace function public.update_store_order_status(target_store uuid,target_order uuid,new_status text)
returns jsonb language plpgsql security definer set search_path=''
as $function$
declare actor uuid:=auth.uid(); old_status text; item record; restored integer:=0;
begin
 if actor is null then raise exception 'Authentication required' using errcode='42501'; end if;
 if target_store is null or not private.has_store_role(target_store,array['owner','admin','staff']) then raise exception 'Store access denied' using errcode='42501'; end if;
 if new_status not in ('confirmed','processing','shipped','delivered','cancelled','returned') then raise exception 'Invalid order status' using errcode='22023'; end if;
 select status into old_status from public.orders where id=target_order and store_id=target_store for update;
 if not found then raise exception 'Order not found' using errcode='22023'; end if;
 if old_status=new_status then return jsonb_build_object('status',old_status,'unchanged',true); end if;
 if not ((old_status='pending' and new_status in ('confirmed','cancelled')) or (old_status='confirmed' and new_status in ('processing','cancelled')) or (old_status='processing' and new_status in ('shipped','cancelled')) or (old_status='shipped' and new_status in ('delivered','returned')) or (old_status='delivered' and new_status='returned')) then
  raise exception 'Order status transition is not allowed' using errcode='22023';
 end if;
 if new_status in ('cancelled','returned') then
  for item in select product_id,quantity from public.order_items where order_id=target_order and store_id=target_store and product_id is not null
  loop
   update public.products set stock_quantity=stock_quantity+item.quantity,updated_at=now() where id=item.product_id and store_id=target_store;
   if found then
    insert into public.inventory_movements(store_id,product_id,movement_type,quantity_delta,note,actor_user_id)
    values(target_store,item.product_id,'return',item.quantity,'Stock restored from order '||target_order,actor);
    restored:=restored+item.quantity;
   end if;
  end loop;
 end if;
 update public.orders set status=new_status,updated_at=now() where id=target_order and store_id=target_store;
 insert into public.audit_logs(store_id,actor_user_id,action,entity_type,entity_id,details)
 values(target_store,actor,'order.status_changed','order',target_order,jsonb_build_object('from',old_status,'to',new_status,'restored_quantity',restored));
 return jsonb_build_object('status',new_status,'restored_quantity',restored);
end
$function$;

revoke all on function public.create_store_product(uuid,text,numeric,integer,text,text) from public,anon;
revoke all on function public.adjust_store_inventory(uuid,uuid,integer,text,text) from public,anon;
revoke all on function public.update_store_order_status(uuid,uuid,text) from public,anon;
grant execute on function public.create_store_product(uuid,text,numeric,integer,text,text) to authenticated;
grant execute on function public.adjust_store_inventory(uuid,uuid,integer,text,text) to authenticated;
grant execute on function public.update_store_order_status(uuid,uuid,text) to authenticated;
