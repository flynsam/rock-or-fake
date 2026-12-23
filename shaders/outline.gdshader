shader_type spatial;
// The ink line: a slightly bigger copy of the mesh, seen from the inside.
render_mode unshaded, cull_front;
uniform vec4 ink : source_color = vec4(0.16, 0.12, 0.25, 1.0);
void fragment() {
	ALBEDO = ink.rgb;
}
