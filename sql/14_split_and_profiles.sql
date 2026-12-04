-- Fase 8c: split activo explicito, alias de perfil neutro y borrado de cuenta.
-- Idempotente. Ejecutar despues de 13 y ANTES de desplegar la app nueva.
begin;

-- ------------------------------------------------------------ split activo
-- Antes la app tomaba "el split con starts_at mas reciente": al insertar el
-- siguiente split (aunque no hubiera empezado) todos perdian puntos y ranking.
alter table public.splits add column if not exists is_current boolean not null default false;

update public.splits set is_current = true
 where id = (select id from public.splits order by starts_at desc limit 1)
   and not exists (select 1 from public.splits where is_current);

-- Solo una fila puede ser la activa.
create unique index if not exists splits_single_current_idx
  on public.splits (is_current) where is_current;

create or replace function public.admin_set_current_split(p_split uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'no autorizado' using errcode = '42501';
  end if;
  if not exists (select 1 from public.splits where id = p_split) then
    raise exception 'split no encontrado';
  end if;
  update public.splits set is_current = false where is_current and id <> p_split;
  update public.splits set is_current = true where id = p_split;
end $$;

-- ---------------------------------------------------------------- perfiles
-- El nombre visible en los rankings ya NO se deriva del nombre real ni del
-- correo de Google: nace como "user_xxxxxxxx" y el usuario lo cambia si quiere.
create or replace function public._ensure_profile(p_user_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_hex text := replace(p_user_id::text, '-', '');
begin
  if p_user_id is null then
    raise exception 'Cannot create a profile without a user id';
  end if;
  if exists (select 1 from public.profiles where id = p_user_id) then
    return;
  end if;

  insert into public.profiles (id, username)
  values (p_user_id, 'user_' || substr(v_hex, 1, 8))
  on conflict do nothing;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    insert into public.profiles (id, username)
    values (p_user_id, 'user_' || substr(v_hex, 1, 24))
    on conflict do nothing;
  end if;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'Could not create a profile for user %', p_user_id;
  end if;
end $$;

create or replace function public.ensure_profile() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  perform public._ensure_profile(auth.uid());
end $$;

create or replace function public.handle_new_auth_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform public._ensure_profile(new.id);
  return new;
end $$;

drop function if exists public._ensure_profile(uuid, text);

revoke all on function public._ensure_profile(uuid) from public, anon, authenticated;
revoke all on function public.handle_new_auth_user() from public, anon, authenticated;
revoke execute on function public.ensure_profile() from public, anon;
grant execute on function public.ensure_profile() to authenticated;
revoke execute on function public.admin_set_current_split(uuid) from public, anon;
grant execute on function public.admin_set_current_split(uuid) to authenticated;

-- OPCIONAL (revisalo antes de descomentar): perfiles ya creados cuyo nombre es
-- exactamente la parte local de su correo. Se sustituyen por un alias neutro.
-- Si alguien eligio ese nombre a proposito, tambien se cambiaria.
--
-- update public.profiles p
--    set username = 'user_' || substr(replace(p.id::text, '-', ''), 1, 8)
--   from auth.users u
--  where u.id = p.id
--    and lower(p.username) = lower(split_part(u.email, '@', 1));

-- ---------------------------------------------------------- borrar cuenta
-- Borra los datos del usuario y su cuenta de acceso. Las ligas que posee se
-- traspasan al miembro mas antiguo; si no hay nadie mas, se eliminan.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); l record; heir uuid;
begin
  if uid is null then
    raise exception 'no autenticado' using errcode = '28000';
  end if;
  if exists (select 1 from public.profiles where id = uid and is_admin) then
    raise exception 'una cuenta de administrador no se puede borrar desde la app';
  end if;

  for l in select id from public.leagues where owner_id = uid loop
    select user_id into heir from public.league_members
     where league_id = l.id and user_id <> uid
     order by joined_at limit 1;
    if heir is null then
      delete from public.leagues where id = l.id;          -- cascada a miembros
    else
      update public.leagues set owner_id = heir where id = l.id;
      update public.league_members set role = 'owner'
       where league_id = l.id and user_id = heir;
    end if;
  end loop;

  delete from public.point_events    where user_id = uid;
  delete from public.predictions     where user_id = uid;
  delete from public.preseason_picks where user_id = uid;
  delete from public.join_failures   where user_id = uid;
  delete from public.league_members  where user_id = uid;
  delete from public.profiles        where id = uid;
  delete from auth.users             where id = uid;
end $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ------------------------------------------- comprobacion final de funciones
-- Aviso (no aborta) si alguna funcion de public es invocable por usuarios
-- autenticados y no esta en la lista esperada: seria un RPC expuesto sin querer.
do $$
declare extra text;
begin
  select string_agg(p.proname, ', ' order by p.proname) into extra
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prokind = 'f'
    and has_function_privilege('authenticated', p.oid, 'execute')
    and p.proname not in (
      'is_admin','is_league_member','create_league','join_league','leave_league',
      'delete_league','league_leaderboard','global_leaderboard','my_global_rank',
      'league_picks','league_preseason_picks','admin_set_result','admin_clear_result',
      'admin_update_series','admin_score_preseason','admin_set_current_split',
      'ensure_profile','delete_my_account');
  if extra is not null then
    raise warning 'Funciones ejecutables por authenticated y no previstas: %', extra;
  end if;
  if exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')) then
    raise exception 'anon puede ejecutar funciones de public';
  end if;
end $$;

commit;
