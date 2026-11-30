-- Crea el perfil al registrarse y repara perfiles ausentes al iniciar sesion.
begin;

create or replace function public._ensure_profile(
  p_user_id uuid,
  p_preferred_username text
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_username text := left(btrim(coalesce(p_preferred_username, '')), 30);
  v_fallback text := 'user_' || substr(replace(p_user_id::text, '-', ''), 1, 24);
begin
  if p_user_id is null then
    raise exception 'Cannot create a profile without a user id';
  end if;

  if exists (select 1 from public.profiles where id = p_user_id) then
    return;
  end if;

  if char_length(v_username) < 3 then
    v_username := v_fallback;
  end if;

  insert into public.profiles (id, username)
  values (p_user_id, v_username)
  on conflict do nothing;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    insert into public.profiles (id, username)
    values (p_user_id, v_fallback)
    on conflict do nothing;
  end if;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'Could not create a profile for user %', p_user_id;
  end if;
end;
$$;

revoke all on function public._ensure_profile(uuid, text)
  from public, anon, authenticated;

create or replace function public.ensure_profile()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_claims jsonb := coalesce(auth.jwt(), '{}'::jsonb);
  v_metadata jsonb := coalesce(v_claims -> 'user_metadata', '{}'::jsonb);
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  perform public._ensure_profile(
    v_user_id,
    coalesce(
      nullif(v_metadata ->> 'full_name', ''),
      nullif(v_metadata ->> 'name', ''),
      nullif(split_part(v_claims ->> 'email', '@', 1), '')
    )
  );
end;
$$;

revoke all on function public.ensure_profile() from public, anon;
grant execute on function public.ensure_profile() to authenticated;

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._ensure_profile(
    new.id,
    coalesce(
      nullif(new.raw_user_meta_data ->> 'full_name', ''),
      nullif(new.raw_user_meta_data ->> 'name', ''),
      nullif(split_part(new.email, '@', 1), '')
    )
  );
  return new;
end;
$$;

revoke all on function public.handle_new_auth_user() from public, anon, authenticated;
drop trigger if exists ensure_profile_after_auth_user_insert on auth.users;
create trigger ensure_profile_after_auth_user_insert
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

commit;
