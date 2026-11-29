-- Enforce tenant consistency for child rows at the relational layer.
-- Preflight found zero cross-store inventory or support-message rows.
alter table public.support_tickets
  add constraint support_tickets_id_store_id_key unique (id, store_id);

alter table public.support_messages
  add constraint support_messages_ticket_same_store_fk
  foreign key (ticket_id, store_id)
  references public.support_tickets (id, store_id)
  on delete cascade;

alter table public.inventory_movements
  add constraint inventory_movements_product_same_store_fk
  foreign key (product_id, store_id)
  references public.products (id, store_id)
  on delete restrict;
