begin;
create table public.materials (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 owner_name text not null default 'Estudiante',
 title text not null check (char_length(trim(title)) between 1 and 160),
 category text not null check (char_length(category) between 1 and 80),
 description text not null check (char_length(trim(description)) between 1 and 5000),
 measurements text not null default 'Sin indicar' check (char_length(measurements) <= 200),
 zone text not null check (char_length(trim(zone)) between 1 and 200),
 status text not null default 'Disponible' check (status in ('Disponible','Reservado','Entregado')),
 photo_path text check (photo_path is null or photo_path = owner_id::text || '/' || id::text || '.jpg'),
 created_at timestamptz not null default now()
);
create index materials_owner_idx on public.materials(owner_id, created_at desc);
create index materials_feed_idx on public.materials(status, created_at desc);
alter table public.materials enable row level security;
revoke all on public.materials from anon, authenticated;
grant select, insert on public.materials to authenticated;
grant update(status) on public.materials to authenticated;
create policy materials_read on public.materials for select to authenticated using ((select public.current_user_is_verified()));
create policy materials_create on public.materials for insert to authenticated with check (owner_id = (select auth.uid()) and (select public.current_user_is_verified()));
create policy materials_status on public.materials for update to authenticated using (owner_id = (select auth.uid()) and (select public.current_user_is_verified())) with check (owner_id = (select auth.uid()) and (select public.current_user_is_verified()));
create function public.material_owner_name() returns trigger language plpgsql security definer set search_path = '' as $$
begin
 select p.full_name into new.owner_name from public.profiles p where p.id = new.owner_id;
 if new.owner_name is null then raise exception 'Profile required'; end if;
 new.created_at := now();
 return new;
end;
$$;
revoke all on function public.material_owner_name() from public, anon, authenticated;
create trigger material_owner_name before insert on public.materials for each row execute function public.material_owner_name();
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values ('material-photos','material-photos',false,5242880,array['image/jpeg']);
create policy material_photos_read on storage.objects for select to authenticated using (bucket_id = 'material-photos' and (select public.current_user_is_verified()) and ((storage.foldername(name))[1] = (select auth.uid())::text or exists (select 1 from public.materials m where m.photo_path = name)));
create policy material_photos_insert on storage.objects for insert to authenticated with check (bucket_id = 'material-photos' and (storage.foldername(name))[1] = (select auth.uid())::text and (select public.current_user_is_verified()));
create policy material_photos_update on storage.objects for update to authenticated using (bucket_id = 'material-photos' and (storage.foldername(name))[1] = (select auth.uid())::text and (select public.current_user_is_verified())) with check (bucket_id = 'material-photos' and (storage.foldername(name))[1] = (select auth.uid())::text and (select public.current_user_is_verified()));
create policy material_photos_delete on storage.objects for delete to authenticated using (bucket_id = 'material-photos' and (storage.foldername(name))[1] = (select auth.uid())::text and (select public.current_user_is_verified()));
commit;
