-- Corrige el nombre y la ruta del jugador G2 sin cambiar su id ni su roster.
begin;

update public.players
set nickname = 'Rooster',
    image_asset = 'equipos/G2/top_rooster.png'
where image_asset = 'equipos/G2/top_soboro.png';

commit;
