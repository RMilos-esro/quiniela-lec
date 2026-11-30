-- Auditoria de seguridad: SOLO LECTURA, no cambia nada. Ejecuta cada bloque.

-- 1) Tablas y vistas: RLS activada y que puede hacer cada rol.
--    Esperado: 'rls' = true en todas las TABLAS (las vistas no la tienen);
--    anon_select = false en todo; nadie salvo funciones puede escribir en
--    point_events, series, scoring_rules, splits, teams, players, rosters.
select c.relname as objeto,
       case c.relkind when 'r' then 'tabla' else 'vista' end as tipo,
       c.relrowsecurity as rls,
       has_table_privilege('anon', c.oid, 'select')          as anon_select,
       has_table_privilege('authenticated', c.oid, 'select') as auth_select,
       has_table_privilege('authenticated', c.oid, 'insert') as auth_insert,
       has_table_privilege('authenticated', c.oid, 'update') as auth_update,
       has_table_privilege('authenticated', c.oid, 'delete') as auth_delete
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r', 'v')
order by tipo, objeto;

-- 2) Funciones del esquema public: quien puede ejecutarlas.
--    Esperado: anon_exec = false en todas. score_series: auth_exec = false.
select p.proname as funcion,
       has_function_privilege('anon', p.oid, 'execute')          as anon_exec,
       has_function_privilege('authenticated', p.oid, 'execute') as auth_exec,
       p.prosecdef as security_definer
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
order by 1;

-- 3) Politicas RLS definidas.
select tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

-- 4) Quien es administrador (debe ser solo tu cuenta).
select p.username, u.email
from public.profiles p join auth.users u on u.id = p.id
where p.is_admin;

-- 5) Usuarios sin perfil (debe salir vacio).
select u.email
from auth.users u left join public.profiles p on p.id = u.id
where p.id is null;