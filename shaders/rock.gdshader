shader_type spatial;
// Cartoon rock: three flat tones per facet, a hard glint and cracks that
// spread with damage. Lit by a fixed lamp, so it needs no scene lights.
render_mode unshaded, cull_back;

uniform vec4 col_dark : source_color = vec4(0.3, 0.3, 0.5, 1.0);
uniform vec4 col_mid : source_color = vec4(0.5, 0.5, 0.8, 1.0);
uniform vec4 col_light : source_color = vec4(0.8, 0.8, 1.0, 1.0);
uniform vec4 col_glint : source_color = vec4(1.0);
uniform float glint_power = 24.0;
uniform float glint_amount = 0.8;
uniform float inner_glow = 0.0;
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lamp : source_color = vec4(1.0);
varying vec3 obj;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest border between voronoi cells.
float crack_edge(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				float d = length(g + hash3(cell + g) - f);
				if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
			}
		}
	}
	return b - a;
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(vec3(-0.45, 0.75, 0.55));
	float d = dot(n, l) * 0.5 + 0.5 + (COLOR.r - 0.5) * 0.22;
	vec3 c = mix(col_dark.rgb, col_mid.rgb, smoothstep(0.40, 0.46, d));
	c = mix(c, col_light.rgb, smoothstep(0.74, 0.80, d));
	c = mix(c, col_light.rgb, inner_glow * smoothstep(-0.2, 1.6, obj.y + COLOR.g * 0.6));
	float s = pow(max(dot(reflect(-l, n), normalize(VIEW)), 0.0), glint_power);
	c = mix(c, col_glint.rgb, smoothstep(0.35, 0.5, s) * glint_amount);
	float rim = pow(1.0 - max(dot(n, normalize(VIEW)), 0.0), 3.0);
	c += rim * 0.18 * col_light.rgb;
	if (damage > 0.001) {
		float e = crack_edge(obj * 1.9 + 3.0);
		float where = hash3(floor(obj * 1.6 + 7.0)).x;
		float w = 0.02 + damage * 0.07;
		float m = (1.0 - smoothstep(w * 0.6, w, e)) * step(where, 0.25 + damage);
		c = mix(c, col_dark.rgb * 0.25, m);
	}
	ALBEDO = c * lamp.rgb;
}
