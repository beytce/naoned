// Celle d'une figurine : elle suit le tissu et le regard (figure_move).
// Silhouette du joueur vue à travers les murs : dessinée seulement là où il n'a pas pu l'être.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled;
stencil_mode read, compare_not_equal, 1;

uniform vec4 tint : source_color = vec4(0.48, 0.36, 1.0, 0.45);

#include "res://scripts/render/figure_move.gdshaderinc"

void vertex() {
	move_figure(VERTEX, NORMAL, UV.x, UV2.x, COLOR.a, MODEL_MATRIX);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
