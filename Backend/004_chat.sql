-- Requiere 003_chat.sql. El nombre queda fijado al abrir la conversación.
begin;

alter table public.conversations
  add column requester_name text not null default 'Estudiante';

update public.conversations c
set requester_name = p.full_name
from public.profiles p
where p.id = c.requester_id;

-- Se conserva el grant de 003: el cliente solo inserta material_id y owner_id.
create function public.conversation_requester_name() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  select p.full_name into new.requester_name
  from public.profiles p where p.id = new.requester_id;
  if new.requester_name is null then raise exception 'Profile required'; end if;
  return new;
end;
$$;
revoke all on function public.conversation_requester_name() from public, anon, authenticated;
create trigger conversation_requester_name before insert on public.conversations
  for each row execute function public.conversation_requester_name();

alter table public.conversations
  drop constraint conversations_requester_id_fkey,
  drop constraint conversations_owner_id_fkey,
  add constraint conversations_requester_id_fkey foreign key (requester_id) references auth.users(id) on delete cascade,
  add constraint conversations_owner_id_fkey foreign key (owner_id) references auth.users(id) on delete cascade;

alter table public.messages
  drop constraint messages_sender_id_fkey,
  add constraint messages_sender_id_fkey foreign key (sender_id) references auth.users(id) on delete cascade;

commit;
