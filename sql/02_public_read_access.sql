begin;

grant usage on schema public to authenticated;
grant select on table
  public.splits,
  public.rosters,
  public.players,
  public.teams
to authenticated;

alter table public.splits enable row level security;
alter table public.rosters enable row level security;
alter table public.players enable row level security;
alter table public.teams enable row level security;

do $$
declare
  item record;
begin
  for item in
    select *
    from (values
      ('splits', 'quiniela_read_splits'),
      ('rosters', 'quiniela_read_rosters'),
      ('players', 'quiniela_read_players'),
      ('teams', 'quiniela_read_teams')
    ) as public_tables(table_name, policy_name)
  loop
    if not exists (
      select 1
      from pg_policies
      where schemaname = 'public'
        and tablename = item.table_name
        and policyname = item.policy_name
    ) then
      execute format(
        'create policy %I on public.%I for select to authenticated using (true)',
        item.policy_name,
        item.table_name
      );
    end if;
  end loop;
end;
$$;

commit;
