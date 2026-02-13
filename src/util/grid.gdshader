shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

uniform float grid_size = 1.0;
uniform float line_thickness = 0.02;
uniform float projection_range = 16.0; // Acts as the cursor size

uniform vec4 line_color : source_color = vec4(0.0, 1.0, 0.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.0, 1.0, 0.0, 0.1);

uniform bool offset_grid = false;

// We pass the raw world position to the fragment shader
varying vec3 v_world_pos;

void vertex() {
	// Just calculate world position here
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// --- Rotation / Projection Logic ---
	// We do this in fragment to ensure it works with any shader compiler setup
	
	// 1. Get the object's Right (X) and Forward (Z) vectors from the Model Matrix
	// We normalize them to ignore the object's scale (so the grid stays real-world size)
	vec3 obj_x = normalize(MODEL_MATRIX[0].xyz);
	vec3 obj_z = normalize(MODEL_MATRIX[2].xyz);
	
	// 2. Project the current pixel's world position onto these axes
	// This creates a "Local World" coordinate system that rotates with the object
	vec2 projected_pos = vec2(
		dot(v_world_pos, obj_x),
		dot(v_world_pos, obj_z)
	);
	
	float dist = distance(v_world_pos, NODE_POSITION_WORLD);
	if (dist > projection_range) {
		discard;
	}
	
	float edge_mask = 1.0 - smoothstep(projection_range * 0.8, projection_range, dist);

	if (offset_grid) {
		projected_pos += grid_size * 0.5;
	}
	
	// --- Grid Math ---
	vec2 df = fract(projected_pos / grid_size);
	vec2 grid = abs(df - 0.5);
	
	float line_x = step(0.5 - (line_thickness / grid_size), grid.x);
	float line_y = step(0.5 - (line_thickness / grid_size), grid.y);
	float is_line = max(line_x, line_y);

	// --- Color Mixing ---
	vec3 final_albedo = mix(fill_color.rgb, line_color.rgb, is_line);
	float final_alpha = mix(fill_color.a, line_color.a, is_line);
	ALBEDO = final_albedo;
	
	// --- Edge Fade ---
	vec2 uv_center_dist = abs(UV - 0.5) * 2.0;
	float fade = 1.0 - max(uv_center_dist.x, uv_center_dist.y);
	//float edge_mask = smoothstep(0.0, 0.2, fade); // square version when not discarding
	ALPHA = final_alpha * edge_mask;
}






//shader_type spatial;
//render_mode unshaded, depth_draw_never, cull_disabled;
//
//uniform float grid_size = 1.0;
//uniform float line_thickness = 0.02;
//
//uniform vec4 line_color : source_color = vec4(0.0, 1.0, 0.0, 1.0);
//uniform vec4 fill_color : source_color = vec4(0.0, 1.0, 0.0, 0.1); 
//
//uniform bool offset_grid = false;
//
//varying vec3 world_pos;
//
//void vertex() {
	//world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
//}
//
//void fragment() {
	//vec2 pos = world_pos.xz;
	//
	//if (offset_grid) {
		//pos += grid_size * 0.5;
	//}
	//
	//// --- Grid Math ---
	//vec2 df = fract(pos / grid_size);
	//vec2 grid = abs(df - 0.5);
	//
	//// Calculate if we are currently on a line pixel (returns 1.0) or a fill pixel (returns 0.0)
	//float line_x = step(0.5 - (line_thickness / grid_size), grid.x);
	//float line_y = step(0.5 - (line_thickness / grid_size), grid.y);
	//float is_line = max(line_x, line_y);
//
	//// --- Color Mixing ---
	//// If is_line is 1.0, we use line_color. If 0.0, we use fill_color.
	//vec3 final_albedo = mix(fill_color.rgb, line_color.rgb, is_line);
	//float final_alpha = mix(fill_color.a, line_color.a, is_line);
//
	//ALBEDO = final_albedo;
	//
	//// --- Edge Fade (Flashlight effect) ---
	//// This prevents hard square edges on your mesh
	//vec2 uv_center_dist = abs(UV - 0.5) * 2.0;
	//float fade = 1.0 - max(uv_center_dist.x, uv_center_dist.y);
	//float edge_mask = smoothstep(0.0, 0.2, fade); // 0.2 creates the softness width
	//
	//ALPHA = final_alpha * edge_mask;
//}
