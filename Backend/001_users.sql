-- Ejecutar una vez en el SQL Editor del proyecto NUEVO de Supabase.
-- Las claves y contraseñas se gestionan en Supabase Auth, no en profiles.
begin;

create table public.institution_domains (
  domain text primary key check (domain = lower(domain)),
  institution text not null
);
insert into public.institution_domains values ('tecsup.edu.pe', 'Tecsup');
alter table public.institution_domains enable row level security;
revoke all on public.institution_domains from anon, authenticated;

-- Política de alta aplicada incluso si alguien llama directamente a la API.
create function public.enforce_institutional_email()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.email is null or not exists (
    select 1 from public.institution_domains d
    where d.domain = lower(split_part(new.email, '@', 2))
      and array_length(string_to_array(new.email, '@'), 1) = 2
  ) then
    raise exception 'Institutional email required';
  end if;
  return new;
end;
$$;
revoke all on function public.enforce_institutional_email() from public, anon, authenticated;
create trigger enforce_institutional_email
  before insert or update of email on auth.users
  for each row execute function public.enforce_institutional_email();

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(full_name) between 1 and 80),
  email text not null,
  institution text not null,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;

-- La comprobación de verificación se consulta en Auth, nunca en metadatos editables.
create function public.current_user_is_verified()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from auth.users u
    join public.institution_domains d on d.domain = lower(split_part(u.email, '@', 2))
    where u.id = auth.uid() and u.email_confirmed_at is not null
  );
$$;
revoke all on function public.current_user_is_verified() from public, anon;
grant execute on function public.current_user_is_verified() to authenticated;
create policy own_verified_profile on public.profiles for select to authenticated
  using (id = (select auth.uid()) and (select public.current_user_is_verified()));

create function public.sync_user_profile()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id, full_name, email, institution)
  select new.id,
    left(coalesce(nullif(trim(new.raw_user_meta_data->>'full_name'), ''), 'Estudiante'), 80),
    lower(new.email), d.institution
  from public.institution_domains d where d.domain = lower(split_part(new.email, '@', 2))
  on conflict (id) do update set email = excluded.email, institution = excluded.institution;
  return new;
end;
$$;
revoke all on function public.sync_user_profile() from public, anon, authenticated;
create trigger sync_user_profile after insert or update of email on auth.users
  for each row execute function public.sync_user_profile();
commit;
