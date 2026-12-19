shader_type canvas_item;
// Voile "écran cathodique" : lignes de balayage + vignette + léger scintillement.

uniform float scan_strength : hint_range(0.0, 0.5) = 0.10;
uniform float line_count = 360.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.45;
uniform float flicker : hint_range(0.0, 0.1) = 0.015;

void fragment() {
	float scan = sin(UV.y * line_count * 3.14159) * 0.5 + 0.5;
	float d = distance(UV, vec2(0.5));
	float vig = smoothstep(0.38, 0.85, d) * vignette_strength;
	float fl = (sin(TIME * 60.0) * 0.5 + 0.5) * flicker;
	COLOR = vec4(0.0, 0.0, 0.0, clamp(scan * scan_strength + vig + fl, 0.0, 1.0));
}
