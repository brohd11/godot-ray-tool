shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 cursor_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float radius = 1.0;
uniform float thickness = 0.1;
uniform float softness = 0.05;

// We use world position passed from vertex
varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 1. CALCULATE DISTANCE
	// Since this is a real mesh, we just check the distance from the
	// pixel's world position to the center of the object.
	float dist = distance(v_world_pos, NODE_POSITION_WORLD);
	
	// 2. DRAW THE RING
	// Same math as the terrain cursor
	float outer_edge = 1.0 - smoothstep(radius - softness, radius, dist);
	float inner_edge = smoothstep(radius - thickness - softness, radius - thickness, dist);
	float ring = outer_edge * inner_edge;

	// 3. MASKING
	if (dist > radius + softness) {
		discard;
	}

	// 4. COLOR
	ALBEDO = cursor_color.rgb;
	ALPHA = cursor_color.a * ring;
}