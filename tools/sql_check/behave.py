import pgserver, psycopg, pathlib, shutil, uuid, tempfile, datetime as dt
HERE = pathlib.Path(__file__).resolve().parent
SQL = HERE.parent.parent / 'sql'
d = pathlib.Path(tempfile.mkdtemp(prefix='pgq_'))
srv = pgserver.get_server(d, cleanup_mode='delete')
admin = psycopg.connect(srv.get_uri(), autocommit=True)
now = dt.datetime.now(dt.timezone.utc)
split_old, split_new = uuid.uuid4(), uuid.uuid4()
admin.execute(pathlib.Path(HERE / 'baseline.sql').read_text())
admin.execute("insert into splits values (%s,'Old',%s),(%s,'LEC Winter 2027',%s)", (split_old, now-dt.timedelta(days=300), split_new, now-dt.timedelta(days=1)))
for f in [SQL / f'{n}.sql' for n in ('12_security_hardening','13_functions_v2','14_split_and_profiles','17_preseason_partial_scoring')]:
    admin.execute(pathlib.Path(f).read_text())

def q(uid, sql, params=None, role='authenticated'):
    """Ejecuta como un usuario de la API en su propia transaccion."""
    with psycopg.connect(srv.get_uri()) as c:
        c.execute(f'set local role {role}')
        if uid: c.execute("select set_config('request.jwt.claim.sub', %s, true)", (str(uid),))
        cur = c.execute(sql, params)
        rows = cur.fetchall() if cur.description else None
        return rows
def err(uid, sql, params=None, role='authenticated'):
    try: q(uid, sql, params, role); return None
    except psycopg.Error as e: return (e.sqlstate, str(e).splitlines()[0])
ok = fail = 0
def check(name, cond, extra=''):
    global ok, fail
    if cond: ok += 1; print('  ok  ', name)
    else: fail += 1; print('  FAIL', name, extra)
def a(sql, params=None):
    cur = admin.execute(sql, params); return cur.fetchall() if cur.description else None

# ---------------- datos
teams = [uuid.uuid4() for _ in range(8)]
for i,t in enumerate(teams): a("insert into teams values (%s,%s,%s,'x')", (t, f'T{i}', f'T{i}'))
U = {k: uuid.uuid4() for k in 'ABCDE'}
for k,u in U.items(): a("insert into auth.users (id,email) values (%s,%s)", (u, f'{k.lower()}.realname@gmail.com'))
sp = uuid.uuid4(); past = uuid.uuid4(); fut = uuid.uuid4(); fut2 = uuid.uuid4()
for sid, when in ((past, now-dt.timedelta(hours=2)), (fut, now+dt.timedelta(days=3)), (fut2, now+dt.timedelta(days=4))):
    a("insert into series (id,split_id,stage,best_of,team_a_id,team_b_id,scheduled_at) values (%s,%s,'regular',3,%s,%s,%s)", (sid, split_new, teams[0], teams[1], when))

print('\n[perfiles / privacidad]')
names = dict(a("select id, username from profiles"))
check('perfil creado por trigger', len(names) == 5)
check('alias neutro (sin email ni nombre)', all(n.startswith('user_') and 'realname' not in n for n in names.values()), names)
check('ensure_profile idempotente', err(U['A'], 'select ensure_profile()') is None)

print('\n[anon y permisos]')
check('anon no lee splits', err(None, 'select * from public.splits', role='anon') is not None)
check('anon no ejecuta join_league', err(None, "select join_league('X')", role='anon') is not None)
check('auth no puede DELETE predictions', err(U['A'], 'delete from predictions')[0] == '42501')
check('auth no puede DELETE preseason_picks', err(U['A'], 'delete from preseason_picks')[0] == '42501')
check('auth no ejecuta score_series', err(U['A'], 'select score_series(%s)', (fut,))[0] == '42501')
check('auth no ejecuta _ensure_profile', err(U['A'], 'select _ensure_profile(%s)', (U['A'],))[0] == '42501')
check('auth no lee join_failures', err(U['A'], 'select * from join_failures')[0] == '42501')
check('auth no puede cambiarse is_admin', err(U['A'], 'update profiles set is_admin = true')[0] == '42501')
check('auth no ve vista standings (eliminada)', err(U['A'], 'select * from public.standings') is not None)
check('auth ve solo su perfil', len(q(U['A'], 'select id from profiles')) == 1)

print('\n[predicciones: cierre por servidor]')
e = err(U['A'], "insert into predictions (user_id,series_id,predicted_winner_id,predicted_loser_wins) values (%s,%s,%s,0)", (U['A'], past, teams[0]))
check('serie empezada -> LQ001', e and e[0] == 'LQ001', e)
check('serie futura OK', err(U['A'], "insert into predictions (user_id,series_id,predicted_winner_id,predicted_loser_wins) values (%s,%s,%s,1)", (U['A'], fut, teams[0])) is None)
e = err(U['A'], "insert into predictions (user_id,series_id,predicted_winner_id,predicted_loser_wins) values (%s,%s,%s,0)", (U['B'], fut, teams[0]))
check('no puede predecir por otro usuario (RLS)', e is not None)
e = err(U['A'], "update predictions set predicted_loser_wins = 5 where series_id=%s", (fut,))
check('marcador invalido rechazado', e and 'marcador' in e[1], e)

print('\n[pretemporada]')
d6 = [teams[i] for i in range(6)]
# split_new empezo ayer -> cerrada
e = err(U['A'], "insert into preseason_picks (user_id,split_id,champion_team_id,playoff_team_ids) values (%s,%s,%s,%s)", (U['A'], split_new, teams[0], d6))
check('pretemporada cerrada -> LQ002', e and e[0] == 'LQ002', e)
split_open = uuid.uuid4(); a("insert into splits (id,name,starts_at) values (%s,'Futuro',%s)", (split_open, now+dt.timedelta(days=30)))
check('abierta: 6 distintos OK', err(U['A'], "insert into preseason_picks (user_id,split_id,champion_team_id,playoff_team_ids) values (%s,%s,%s,%s)", (U['A'], split_open, teams[0], d6)) is None)
e = err(U['B'], "insert into preseason_picks (user_id,split_id,champion_team_id,playoff_team_ids) values (%s,%s,%s,%s)", (U['B'], split_open, teams[0], [teams[0]]*6))
check('repetidos rechazados', e is not None, e)
e = err(U['B'], "insert into preseason_picks (user_id,split_id,champion_team_id,playoff_team_ids) values (%s,%s,%s,%s)", (U['B'], split_open, teams[0], [teams[0]]+[uuid.uuid4() for _ in range(5)]))
check('equipos inexistentes rechazados', e is not None, e)

print('\n[admin y puntuacion]')
a("update profiles set is_admin = true where id = %s", (U['E'],))
check('no-admin no puede set_result', err(U['A'], 'select admin_set_result(%s,2,0)', (fut,))[0] == '42501')
# B predice fut 2-0 teams[0]; A ya predijo (loser 1)
q(U['B'], "insert into predictions (user_id,series_id,predicted_winner_id,predicted_loser_wins) values (%s,%s,%s,0)", (U['B'], fut, teams[0]))
check('admin set_result valido', err(U['E'], 'select admin_set_result(%s,2,0)', (fut,)) is None)
pts = dict(a("select user_id, sum(points) from point_events group by 1"))
check('B: ganador+marcador exacto = 5', pts.get(U['B']) == 5, pts)
check('A: solo ganador = 3', pts.get(U['A']) == 3, pts)
check('set_result idempotente (no duplica)', err(U['E'], 'select admin_set_result(%s,2,0)', (fut,)) is None and a("select count(*) from point_events")[0][0] == 3)
check('marcador invalido (3-0 en Bo3)', err(U['E'], 'select admin_set_result(%s,3,0)', (fut,)) is not None)
check('clear_result borra puntos', err(U['E'], 'select admin_clear_result(%s)', (fut,)) is None and a("select count(*) from point_events")[0][0] == 0)
q(U['E'], 'select admin_set_result(%s,2,1)', (fut,))
check('2-1 puntua a A (ganador+exacto)', dict(a("select user_id, sum(points) from point_events group by 1")).get(U['A']) == 5)
e = err(U['E'], 'select admin_update_series(%s,%s,%s,%s)', (past, now+dt.timedelta(days=9), teams[0], teams[1]))
check('serie empezada: no mover fecha', e and 'empezado' in e[1], e)
e = err(U['E'], 'select admin_update_series(%s,%s,%s,%s)', (fut2, now+dt.timedelta(days=5), teams[2], teams[3]))
check('futura sin predicciones: mover y cambiar equipos OK', e is None, e)
check('misma fecha en serie empezada OK', err(U['E'], 'select admin_update_series(%s,%s,%s,%s)', (past, a("select scheduled_at from series where id=%s",(past,))[0][0], teams[0], teams[1])) is None)
# preseason scoring
e = err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[0], d6))
check('puntuar pretemporada aun abierta -> rechazado', e and 'abierta' in e[1], e)
a("update splits set starts_at = now() - interval '1 hour' where id=%s", (split_open,))
check('campeon fuera de los 6 -> rechazado', 'campeon' in (err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[7], d6)) or ('',''))[1])
check('5 equipos -> rechazado', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[0], d6[:5])) is not None)
check('puntuar pretemporada OK', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[0], d6)) is None)
check('A: campeon 10 + 6 equipos x2 = 22', a("select sum(points) from point_events where user_id=%s and ref_key like 'pre:%%'", (U['A'],))[0][0] == 22)
check('ref_key del campeon incluye el split', a("select count(*) from point_events where user_id=%s and split_id=%s and ref_key=('pre:' || %s::text || ':champion')", (U['A'], split_open, split_open))[0][0] == 1)
check('ref_key de playoffs incluye el split', a("select count(*) from point_events where user_id=%s and split_id=%s and ref_key like ('pre:' || %s::text || ':playoff:%%')", (U['A'], split_open, split_open))[0][0] == 6)
check('puntuar dos veces no duplica', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[0], d6)) is None and a("select sum(points) from point_events where user_id=%s and ref_key like 'pre:%%'", (U['A'],))[0][0] == 22)
check('campeon solo acepta lista nula', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[1], None)) is None)
check('campeon solo conserva puntos de playoffs', a("select sum(points) from point_events where user_id=%s and split_id=%s and reason='playoff_team'", (U['A'], split_open))[0][0] == 12)
check('campeon solo recalcula solo esa categoria', a("select count(*) from point_events where user_id=%s and split_id=%s and reason='champion'", (U['A'], split_open))[0][0] == 0)
check('recalcular ambas categorias restaura el campeon', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, teams[0], d6)) is None)
check('playoffs solos aceptan campeon nulo', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, None, d6)) is None)
check('playoffs solos conservan puntos de campeon', a("select sum(points) from point_events where user_id=%s and split_id=%s and reason='champion'", (U['A'], split_open))[0][0] == 10)
check('no se puede puntuar con ambas categorias nulas', err(U['E'], 'select admin_score_preseason(%s,%s,%s)', (split_open, None, None)) is not None)

print('\n[ligas]')
lid = q(U['A'], "select create_league('Los Crack', 'desc')")[0][0]
code = a("select invite_code from leagues where id=%s", (lid,))[0][0]
check('codigo de invitacion de 10 caracteres', len(code) == 10 and code == code.upper(), code)
check('B se une con codigo (minusculas)', q(U['B'], 'select join_league(%s)', (code.lower(),))[0][0] == lid)
check('unirse dos veces es idempotente', q(U['B'], 'select join_league(%s)', (code,))[0][0] == lid)
check('codigo inexistente -> NULL (no excepcion)', q(U['C'], "select join_league('ZZZZZZZZZZ')")[0][0] is None)
for _ in range(9): q(U['C'], "select join_league('ZZZZZZZZZZ')")
e = err(U['C'], "select join_league('ZZZZZZZZZZ')")
check('11o intento fallido -> LQ004', e and e[0] == 'LQ004', e)
e = err(U['C'], 'select join_league(%s)', (code,))
check('bloqueado incluso con codigo correcto', e and e[0] == 'LQ004', e)
check('C no ve la liga (RLS)', q(U['C'], 'select count(*) from leagues')[0][0] == 0)
check('B ve la liga', q(U['B'], 'select count(*) from leagues')[0][0] == 1)
check('limite 10 ligas propias', all(err(U['D'], "select create_league(%s)", (f'Liga numero {i}',)) is None for i in range(10)) and (err(U['D'], "select create_league('Una mas!')") or ('',))[0] == 'LQ005')
check('nombre corto rechazado', err(U['A'], "select create_league('ab')") is not None)
check('nombre NULL rechazado limpio', err(U['A'], "select create_league(null)") is not None)
lb = q(U['A'], 'select rank, username, points from league_leaderboard(%s,%s)', (lid, split_new))
check('ranking de liga: A y B', len(lb) == 2 and lb[0][2] >= lb[1][2], lb)
check('C no puede ver ranking ajeno', len(q(U['C'], 'select * from league_leaderboard(%s,%s)', (lid, split_new))) == 0)
picks = q(U['B'], 'select username, series_id from league_picks(%s,%s)', (lid, split_new))
check('picks solo de series empezadas (past/fut2 sin picks; fut aun futura)', picks == [], picks)
check('propietario no puede salir', 'propietario' in (err(U['A'], 'select leave_league(%s)', (lid,)) or ('',''))[1])
check('no propietario no elimina', err(U['B'], 'select delete_league(%s)', (lid,)) is not None)

print('\n[ranking global]')
r = q(U['A'], 'select rank, points, total from my_global_rank(%s)', (split_new,))
check('my_global_rank devuelve mi fila y el total real', len(r) == 1 and r[0][2] == 5, r)
check('global_leaderboard OK', len(q(U['A'], 'select * from global_leaderboard(%s)', (split_new,))) == 5)

print('\n[split activo]')
check('backfill: activo = el mas reciente al migrar', a("select name from splits where is_current")[0][0] == 'LEC Winter 2027')
check('insertar split posterior (Futuro) NO cambia el activo', a("select name from splits where is_current")[0][0] == 'LEC Winter 2027')
cur = a("select name from splits where is_current")
check('exactamente un split activo', len(cur) == 1, cur)
check('no-admin no puede cambiar split activo', err(U['A'], 'select admin_set_current_split(%s)', (split_new,))[0] == '42501')
check('admin cambia split activo', err(U['E'], 'select admin_set_current_split(%s)', (split_open,)) is None and a("select name from splits where is_current")[0][0] == 'Futuro')
check('exactamente un activo tras el cambio', a("select count(*) from splits where is_current")[0][0] == 1)
q(U['E'], 'select admin_set_current_split(%s)', (split_new,))
try: admin.execute("update splits set is_current = true"); check('indice unico bloquea 2 activos', False)
except psycopg.Error as e: check('indice unico bloquea 2 activos', e.sqlstate == '23505')

print('\n[borrar cuenta]')
lid2 = q(U['B'], "select create_league('Liga de B')")[0][0]
code2 = a("select invite_code from leagues where id=%s", (lid2,))[0][0]
q(U['C'], 'select 1')  # C bloqueado por intentos: espera
a("delete from join_failures")
q(U['C'], 'select join_league(%s)', (code2,))
check('admin no puede borrar su cuenta desde la app', err(U['E'], 'select delete_my_account()') is not None)
check('B borra su cuenta', err(U['B'], 'select delete_my_account()') is None)
check('B ya no existe en auth.users ni profiles', a("select count(*) from auth.users where id=%s", (U['B'],))[0][0] == 0 and a("select count(*) from profiles where id=%s", (U['B'],))[0][0] == 0)
check('sin datos huerfanos de B', a("select (select count(*) from predictions where user_id=%s)+(select count(*) from point_events where user_id=%s)+(select count(*) from league_members where user_id=%s)", (U['B'],)*3)[0][0] == 0)
check('liga de B traspasada a C', a("select owner_id from leagues where id=%s", (lid2,))[0][0] == U['C'] and a("select role from league_members where league_id=%s and user_id=%s", (lid2, U['C']))[0][0] == 'owner')
check('liga de A (donde B era miembro) intacta', a("select count(*) from league_members where league_id=%s", (lid,))[0][0] == 1)
check('A borra su cuenta: su liga queda sin miembros -> eliminada', err(U['A'], 'select delete_my_account()') is None and a("select count(*) from leagues where id=%s", (lid,))[0][0] == 0)

print(f'\n{ok} correctas, {fail} fallidas')
raise SystemExit(1 if fail else 0)
