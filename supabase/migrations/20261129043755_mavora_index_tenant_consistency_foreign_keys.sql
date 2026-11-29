-- Cover the composite foreign keys added for tenant consistency.
create index if not exists inventory_movements_product_store_fk_idx
  on public.inventory_movements (product_id, store_id);

create index if not exists support_messages_ticket_store_fk_idx
  on public.support_messages (ticket_id, store_id);
