shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled;

uniform vec4 cursor_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float radius = 1.0;
uniform float thickness = 0.1; // Thickness of the ring
uniform float softness = 0.05; // Fades the edges for AA

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

void vertex() {
}

void fragment() {
	// 1. DEPTH RECONSTRUCTION
	float depth = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec4 world = INV_VIEW_MATRIX * vec4(view.xyz, 1.0);
	
	// 2. CALCULATE DISTANCE
	// Distance from the center of the mesh to the terrain point
	float dist = distance(world.xyz, NODE_POSITION_WORLD);
	
	// 3. DRAW THE RING / CIRCLE
	// We want a ring that exists between (radius) and (radius - thickness)
	
	// Outer edge
	float outer_edge = 1.0 - smoothstep(radius - softness, radius, dist);
	
	// Inner edge (Delete this section if you want a solid filled circle)
	float inner_edge = smoothstep(radius - thickness - softness, radius - thickness, dist);
	float ring = outer_edge * inner_edge; // Intersect them to make a ring
	
	// If you want a solid circle, just use: float ring = outer_edge;

	// 4. MASKING
	// Hard cut to prevent processing pixels way outside the area
	if (dist > radius + softness) {
		discard;
	}

	// 5. COLOR
	ALBEDO = cursor_color.rgb;
	ALPHA = cursor_color.a * ring;
}