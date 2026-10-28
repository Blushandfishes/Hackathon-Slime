shader_type canvas_item;
render_mode unshaded;

uniform sampler2D next_world : filter_linear, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 anchor = vec2(0.8625, 0.7);
uniform float proximity : hint_range(0.0, 1.0) = 0.0;
uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float time = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float preview_ready : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 original_frame = texture(screen_texture, SCREEN_UV).rgb;
	vec3 final_frame = texture(next_world, SCREEN_UV).rgb;
	// Logical world pixels preserve the same effect at every output resolution.
	vec2 room_size = vec2(320.0, 180.0);
	vec2 point = (SCREEN_UV - anchor) * room_size;
	float radius = length(point);
	vec2 radial = point / max(radius, 0.001);
	float near = smoothstep(0.0, 1.0, proximity);
	float opening = clamp(openness, 0.0, 1.0);
	float ready = clamp(preview_ready, 0.0, 1.0);
	float falloff = exp(-radius * radius / 4900.0);
	float wave = sin(radius * 0.21 - time * 4.8);

	// The flat world bends into the light, while the actual 3D scene becomes
	// visible inside it. The preview's camera/player initially meets the portal.
	vec2 bent = point * (1.0 - near * falloff * 0.085);
	bent += radial * wave * near * falloff * 2.8;
	bent.y += sin(point.x * 0.06 + time * 2.2) * near * falloff * 1.4;
	vec2 bent_uv = clamp(anchor + bent / room_size, vec2(0.0), vec2(1.0));
	vec3 flat_color = texture(screen_texture, bent_uv).rgb;
	vec2 portal_uv = vec2(0.5) + (SCREEN_UV - anchor) * 0.5;
	float settle = smoothstep(0.0, 1.0, opening);
	vec2 world_uv = mix(portal_uv, SCREEN_UV, settle);
	vec3 world = texture(next_world, world_uv).rgb;

	vec2 aperture = mix(vec2(10.0, 7.0), vec2(67.0, 48.0), near);
	float oval = length(point / aperture);
	float glimpse = (1.0 - smoothstep(0.35, 1.15, oval)) * near * ready;
	vec3 approached = mix(flat_color, world, glimpse * 0.90);
	float halo = exp(-oval * oval * 1.15) * near;
	float caustic = pow(max(wave, 0.0), 16.0) * falloff * near;
	approached += vec3(0.018, 0.105, 0.16) * halo;
	approached += vec3(0.025, 0.12, 0.19) * caustic;

	// Perspective projection of a sheet rotating about the portal's vertical
	// axis. Recover its source coordinates so its pivot never slides.
	float angle = opening * 1.5707963;
	float cosine = max(cos(angle), 0.002);
	float sine = sin(angle);
	vec2 screen_offset = SCREEN_UV - anchor;
	float denominator = cosine - screen_offset.x * sine * 0.45;
	float paper_x = screen_offset.x / max(denominator, 0.002);
	float depth = 1.0 + paper_x * sine * 0.45;
	vec2 paper_uv = anchor + vec2(paper_x, screen_offset.y * depth);
	float inside = step(0.0, paper_uv.x) * step(paper_uv.x, 1.0)
		* step(0.0, paper_uv.y) * step(paper_uv.y, 1.0)
		* step(0.002, denominator);
	vec3 paper = texture(screen_texture, clamp(paper_uv, vec2(0.0), vec2(1.0))).rgb;
	paper *= mix(1.0, 0.80, sine);

	// The opening grows from the light as the sheet turns. This also preserves
	// the already-visible glimpse when the player first presses Z.
	vec2 paper_point = (paper_uv - anchor) * room_size;
	vec2 hole_size = aperture + vec2(210.0, 155.0) * opening;
	float hole = (1.0 - smoothstep(0.35, 1.15, length(paper_point / hole_size)))
		* max(near * 0.90, smoothstep(0.0, 0.35, opening));
	float paper_alpha = inside * (1.0 - hole)
		* (1.0 - smoothstep(0.30, 0.95, opening));
	vec3 unfolded = mix(world, paper, paper_alpha);
	float edge_distance = min(min(paper_uv.x, 1.0 - paper_uv.x),
		min(paper_uv.y, 1.0 - paper_uv.y));
	float paper_edge = exp(-max(edge_distance, 0.0) * 220.0) * inside;
	unfolded += vec3(0.06, 0.25, 0.33) * paper_edge * sine * paper_alpha;
	vec3 result = mix(approached, unfolded,
		smoothstep(0.0, 0.10, opening) * ready);

	// A thin expanding wave, sparse orbiting sparks, and a breathing core.
	// All disappear before the final frame, leaving the exact live 3D image.
	float veil = 1.0 - smoothstep(0.55, 1.0, opening);
	float shock = exp(-pow((radius - pulse * 260.0) / 4.0, 2.0))
		* (1.0 - pulse) * step(0.001, pulse);
	result += vec3(0.12, 0.43, 0.58) * shock * veil;
	for (int i = 0; i < 7; i++) {
		float index = float(i);
		float orbit = index * 0.8975979 + time * 0.13;
		float travel = fract(time * 0.09 + index * 0.137);
		vec2 spark_at = vec2(cos(orbit), sin(orbit)) * (12.0 + travel * 41.0);
		float spark = exp(-dot(point - spark_at, point - spark_at) / 0.60);
		result += vec3(0.28, 0.60, 0.75) * spark
			* sin(travel * 3.1415926) * near * veil;
	}
	float core = exp(-radius * radius / 21.0) * near * veil;
	result += vec3(0.03, 0.16, 0.22) * core * (0.85 + 0.15 * sin(time * 2.6));

	// Exact endpoints make enabling the effect and handing over the viewport
	// invisible: no tint, residual ring, crop, or second scene at either end.
	float unchanged = (1.0 - step(0.000001, openness))
		* (1.0 - step(0.000001, proximity));
	result = mix(result, original_frame, unchanged);
	result = mix(result, final_frame, step(1.0, openness) * step(1.0, preview_ready));
	COLOR = vec4(result, 1.0);
}
