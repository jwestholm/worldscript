shader_type spatial;
// Bussens färgband (kinden city_traffic): färgen ur multimeshens custom data.
varying vec3 band;

void vertex() {
	band = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = band;
	ROUGHNESS = 0.4;
}
