shader_type spatial;
render_mode unshaded, cull_back;

// Nödutgångsskyltens lysande front: hörnens färg (grön platta, vit gubbe). "on" = 0 när den skjutits sönder
// (motorns släckning byter till en kopia med on = 0); då är den nästan svart.
uniform float on = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.06, 1.0, on);
}
