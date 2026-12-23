shader_type canvas_item;
// Andra passet i painter.gd: förmultiplicerad färg -> vanlig alfa (annars blir kanterna mörka).
render_mode blend_disabled;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.a > 0.001 ? c.rgb / c.a : vec3(0.0), c.a);
}
