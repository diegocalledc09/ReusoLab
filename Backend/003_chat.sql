-- Ejecutar una vez en el proyecto con 001 y 002 ya instalados.
begin;
create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  material_id uuid not null references public.materials(id) on delete cascade,
  requester_id uuid not null default auth.uid() references auth.users(id),
  owner_id uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (material_id, requester_id),
  check (requester_id <> owner_id)
);
create index conversations_requester on public.conversations(requester_id);
create index conversations_owner on public.conversations(owner_id);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null default auth.uid() references auth.users(id),
  body text not null check (length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index messages_history on public.messages(conversation_id, created_at, id);
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
revoke all on public.conversations, public.messages from public, anon, authenticated;
grant select on public.conversations, public.messages to authenticated;
grant insert(material_id, owner_id) on public.conversations to authenticated;
grant insert(id, conversation_id, body) on public.messages to authenticated;
create policy read_my_chats on public.conversations for select to authenticated using (
  (select public.current_user_is_verified()) and (select auth.uid()) in (requester_id, owner_id)
);
create policy start_chat on public.conversations for insert to authenticated with check (
  (select public.current_user_is_verified()) and requester_id = (select auth.uid())
  and exists (select 1 from public.materials m where m.id = material_id
    and m.owner_id = conversations.owner_id and m.status = 'Disponible')
);
-- RLS de conversations comprueba que el usuario sea participante verificado.
create policy read_chat_messages on public.messages for select to authenticated using (
  exists (select 1 from public.conversations c where c.id = conversation_id)
);
create policy send_chat_message on public.messages for insert to authenticated with check (
  sender_id = (select auth.uid()) and exists (
    select 1 from public.conversations c where c.id = conversation_id
  )
);
commit;
