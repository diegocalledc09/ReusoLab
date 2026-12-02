begin;

alter table public.materials drop constraint materials_status_check,
  add constraint materials_status_check check (status in ('Disponible','Reservado','Entregado','Retirado')),
  add constraint materials_retired_without_photo check (status <> 'Retirado' or photo_path is null);

grant update(title, category, description, measurements, zone, photo_path)
  on public.materials to authenticated;

create function public.guard_material_edit() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if old.status in ('Entregado','Retirado') and
    (old.title, old.category, old.description, old.measurements, old.zone, old.photo_path)
    is distinct from
    (new.title, new.category, new.description, new.measurements, new.zone, new.photo_path) then
    raise exception 'Esta publicación ya no se puede editar.';
  end if;
  if (old.status = 'Entregado' and new.status = 'Retirado')
    or (old.status = 'Retirado' and new.status <> 'Retirado') then
    raise exception 'Cambio de estado no permitido.';
  end if;
  return new;
end;
$$;
revoke all on function public.guard_material_edit() from public, anon, authenticated;
create trigger guard_material_edit before update on public.materials
  for each row execute function public.guard_material_edit();

-- El dueño de la función lee conversations sin reentrar en sus políticas RLS.
create function public.is_material_participant(p_material_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.conversations c
    where c.material_id = p_material_id
      and (select auth.uid()) in (c.requester_id, c.owner_id)
  );
$$;
revoke all on function public.is_material_participant(uuid) from public, anon;
grant execute on function public.is_material_participant(uuid) to authenticated;

alter policy materials_read on public.materials to authenticated using (
  (select public.current_user_is_verified()) and case
    when status <> 'Retirado' then true
    when owner_id = (select auth.uid()) then true
    else public.is_material_participant(id)
  end
);
commit;

-- Rollback manual. Resolver primero el destino de las filas con estado Retirado.
-- begin;
-- alter policy materials_read on public.materials to authenticated
--   using ((select public.current_user_is_verified()));
-- drop function public.is_material_participant(uuid);
-- revoke update(title, category, description, measurements, zone, photo_path)
--   on public.materials from authenticated;
-- drop trigger guard_material_edit on public.materials;
-- drop function public.guard_material_edit();
-- alter table public.materials drop constraint materials_retired_without_photo,
--   drop constraint materials_status_check,
--   add constraint materials_status_check check (status in ('Disponible','Reservado','Entregado'));
-- commit;
