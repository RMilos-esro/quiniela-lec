-- Borrado de un usuario por un administrador. Idempotente.
begin;

create or replace function public.admin_delete_user(p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare l record; heir uuid;
begin
  -- Con sesion: solo admins. Sin sesion (SQL Editor) pasa; anon no puede
  -- ejecutarla porque se le retira el permiso mas abajo.
  if auth.uid() is not null and not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = p_user) then
    raise exception 'usuario no encontrado';
  end if;
  if exists (select 1 from public.profiles where id = p_user and is_admin) then
    raise exception 'una cuenta de administrador no se puede borrar';
  end if;

  for l in select id from public.leagues where owner_id = p_user loop
    select user_id into heir from public.league_members
     where league_id = l.id and user_id <> p_user
     order by joined_at limit 1;
    if heir is null then
      delete from public.leagues where id = l.id;
    else
      update public.leagues set owner_id = heir where id = l.id;
      update public.league_members set role = 'owner'
       where league_id = l.id and user_id = heir;
    end if;
  end loop;

  delete from public.point_events    where user_id = p_user;
  delete from public.predictions     where user_id = p_user;
  delete from public.preseason_picks where user_id = p_user;
  delete from public.join_failures   where user_id = p_user;
  delete from public.league_members  where user_id = p_user;
  delete from public.profiles        where id = p_user;
  delete from auth.users             where id = p_user;
end $$;

revoke execute on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;

commit;