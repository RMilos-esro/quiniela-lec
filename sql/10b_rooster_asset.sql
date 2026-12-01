-- Corrige el nombre y la ruta del jugador G2 sin cambiar su id ni su roster.
begin;

update public.players
set nickname = 'Rooster',
    image_asset = 'equipos/G2/top_rooster.png'
where lower(image_asset) in (
  'equipos/g2/top_soboro.png',
  'equipos/g2/top_rooster.png'
);

commit;
