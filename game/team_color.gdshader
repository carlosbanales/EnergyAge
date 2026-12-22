shader_type canvas_item;
// Swaps the blue parts of a sprite (shirts, roofs, lights, panels) for the owner's colour.

uniform vec3 team : source_color = vec3(1.0, 0.35, 0.3);

void fragment() {
	float high = max(COLOR.r, max(COLOR.g, COLOR.b));
	float low = min(COLOR.r, min(COLOR.g, COLOR.b));
	// blue to cyan: blue is the strongest channel, red the weakest, and it is not nearly grey
	if (COLOR.b >= high - 0.001 && COLOR.r <= COLOR.g + 0.12 && high - low > high * 0.38) {
		vec3 tinted = team * high;
		COLOR.rgb = mix(tinted, vec3(high), low / max(high, 0.001) * 0.5);   // keep pale highlights pale
	}
}
