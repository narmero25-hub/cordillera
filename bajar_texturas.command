#!/bin/zsh
# Baja las texturas nuevas de Poly Haven (gratis, CC0) a tex/ph/: color, relieve y rugosidad de cada material.
# Por defecto en 2K. Más liviano: ./bajar_texturas.command 1k   Más detalle: ./bajar_texturas.command 4k
# Si una ya está bajada, no la vuelve a bajar. Después abre Jugar.command (la primera vez las importa).
cd "$(dirname "$0")" || exit 1
RES=${1:-2k}
mkdir -p tex/ph
echo "Bajando texturas en $RES a tex/ph/ …"
ok=0; mal=0
while read c i; do
  [ -z "$c" ] && continue
  for par in "diff:" "nor_gl:-n" "rough:-r"; do
    k=${par%%:*}; suf=${par#*:}; f="tex/ph/$c$suf.jpg"
    if [ -s "$f.$RES" ]; then ok=$((ok+1)); continue; fi
    base="https://dl.polyhaven.org/file/ph-assets/Textures/jpg/$RES/$i/${i}"
    if curl -sfL --retry 3 "${base}_${k}_$RES.jpg" -o "$f" || { [ $k = diff ] && curl -sfL --retry 3 "${base}_albedo_$RES.jpg" -o "$f"; }; then
      : > "$f.$RES"; ok=$((ok+1)); printf "."
    else
      rm -f "$f"; mal=$((mal+1)); echo "\nNo se pudo bajar $c$suf ($i)"
    fi
  done
done <<'LISTA'
ade granite_tile
alf beige_wall_001
alu metal_plate_02
and gravel_embedded_concrete
bah brown_mud_dry
bal floor_tiles_06
bar brown_mud_leaves_01
c-pal palm_tree_bark
c-pin pine_bark
c-rob tree_bark_03
c-sau bark_brown_02
c-yar bark_brown_01
cor jolcham_oak_bark_01
cos hessian_230
cue brown_leather
enc white_plaster_02
hoj forrest_ground_01
hum worn_mossy_plasterwall
lac red_brick
lad red_brick_03
mad wood_planks
mus roof_tiles_14
oxi rusty_metal_02
pan painted_plaster_wall
par concrete_floor_02
pas sparse_grass
pel wood_peeling_paint_weathered
pen mossy_rock
pie rustic_stone_wall_02
pos weathered_brown_planks
pue wood_cabinet_worn_long
rio ganges_river_pebbles
roc rock_boulder_dry
teb roof_09
tej clay_roof_tiles_02
tie dirt
via-agr asphalt_06
via-bar brown_mud_02
via-cas gravel_road
via-cra cracked_concrete
via-gri asphalt_04
via-hue brown_mud_03
via-lis asphalt_02
via-pdr stony_dirt_path
via-rem worn_asphalt
via-roj red_laterite_soil_stones
via-sec mud_cracked_dry_03
vie cracked_concrete_wall
zin corrugated_iron
LISTA
echo "\nListo: $ok texturas bien, $mal con error. Ahora abre Jugar.command."
