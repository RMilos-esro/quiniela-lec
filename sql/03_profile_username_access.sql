begin;

grant usage on schema public to authenticated;
grant select (id, username) on table public.profiles to authenticated;
grant update (username) on table public.profiles to authenticated;

alter table public.profiles enable row level security;

do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'quiniela_read_own_profile'
  ) then
    create policy quiniela_read_own_profile
      on public.profiles
      for select
      to authenticated
      using ((select auth.uid()) = id);
  end if;

  if not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'profiles'
      and policyname = 'quiniela_update_own_profile'
  ) then
    create policy quiniela_update_own_profile
      on public.profiles
      for update
      to authenticated
      using ((select auth.uid()) = id)
      with check ((select auth.uid()) = id);
  end if;
end;
$$;

commit;
