shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 神社門口的紫色鬼火，往上飄。power 越大火越旺。

uniform float power = 0.45;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float h = 1.0 - UV.y;
	vec2 p = vec2(UV.x * 5.0, UV.y * 4.0 + TIME * 1.6);
	float n = noise(p) * 0.65 + noise(p * 2.1) * 0.35;
	float side = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
	float fire = side * (0.35 + power) + (n - 0.5) * 0.8 - h * 0.85;
	// 分成幾階顏色，跟場景的平塗風格一致
	vec3 col = mix(vec3(0.10, 0.02, 0.22), vec3(0.26, 0.06, 0.50), 1.0 - h);
	col = mix(col, vec3(0.56, 0.12, 0.88), step(0.0, fire));
	col = mix(col, vec3(0.88, 0.36, 1.0), step(0.2, fire));
	col = mix(col, vec3(1.0, 0.85, 1.0), step(0.42, fire));
	ALBEDO = col;
}
