shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// --- Uniforms from your existing setup ---
uniform vec4 fill_color : source_color = vec4(0.0, 1.0, 0.0, 0.1);
uniform vec4 line_color : source_color = vec4(0.0, 1.0, 0.0, 1.0);
uniform float grid_size = 1.0;
uniform float line_thickness = 0.02;
uniform bool offset_grid = false;

// --- Uniforms for the Projection logic ---
uniform float projection_range = 16.0; // Acts as the cursor size
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

void vertex() {
}

void fragment() {
	// -------------------------------------------
	// 1. DEPTH RECONSTRUCTION (The "Projector" Part)
	// -------------------------------------------
	float depth = texture(depth_texture, SCREEN_UV).x;
	
	// Turn screen pixel back into a 3D World Coordinate
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec4 world = INV_VIEW_MATRIX * vec4(view.xyz, 1.0);
	
	// -------------------------------------------
	// 2. MASKING (The "Volume" Part)
	// -------------------------------------------
	// Calculate distance from the center of the Cube Mesh
	float dist = distance(world.xyz, NODE_POSITION_WORLD);
	
	// If the terrain is outside the cursor's range, discard
	if (dist > projection_range) {
		discard;
	}
	
	// Create a soft fade at the outer edge of the circle
	// (Replaces your old square UV fade)
	float edge_mask = 1.0 - smoothstep(projection_range * 0.8, projection_range, dist);

	// -------------------------------------------
	// 3. GRID MATH (The "Old Shader" Part)
	// -------------------------------------------
	
	// Get the object's local axes to support rotation
	vec3 obj_x = normalize(MODEL_MATRIX[0].xyz);
	vec3 obj_z = normalize(MODEL_MATRIX[2].xyz);
	
	// Project the reconstructed world position onto these axes
	vec2 projected_pos = vec2(
		dot(world.xyz, obj_x),
		dot(world.xyz, obj_z)
	);

	if (offset_grid) {
		projected_pos += grid_size * 0.5;
	}
	
	vec2 df = fract(projected_pos / grid_size);
	vec2 grid = abs(df - 0.5);
	float line_x = step(0.5 - (line_thickness / grid_size), grid.x);
	float line_y = step(0.5 - (line_thickness / grid_size), grid.y);
	float is_line = max(line_x, line_y);
	
	
	vec3 final_albedo = mix(fill_color.rgb, line_color.rgb, is_line);
	float final_alpha = mix(fill_color.a, line_color.a, is_line);

	ALBEDO = final_albedo;
	ALPHA = final_alpha * edge_mask;
}