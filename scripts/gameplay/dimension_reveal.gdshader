shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float openness : hint_range(0.0, 1.0) = 0.0;
uniform float proximity : hint_range(0.0, 1.0) = 0.0;
uniform float warp_active : hint_range(0.0, 1.0) = 0.0;
uniform float effect_time = 0.0;
uniform float pulse = 0.0;
uniform float view_zoom = 1.0;
uniform vec2 anchor = vec2(0.5125, 0.5222);

void fragment() {
	// Room pixels are independent of the high-resolution output viewport.
	vec2 room_size = vec2(320.0, 180.0);
	vec2 screen = anchor + (SCREEN_UV - anchor) / view_zoom;
	vec2 pixels = (screen - anchor) * room_size;
	float radius = length(pixels);
	float near = smoothstep(0.0, 1.0, proximity) * warp_active;
	float veil = 1.0 - openness;
	vec3 dark = vec3(0.018, 0.025, 0.043);

	// Approaching widens the aperture; no room leaks through before the wall hit.
	vec2 aperture = mix(vec2(22.0, 10.0), vec2(105.0, 70.0), near);
	float oval = length(pixels / aperture);
	float halo = exp(-oval * oval * 1.55);
	float reveal_mask = (1.0 - smoothstep(0.45, 1.12, oval)) * near;
	vec2 radial = pixels / max(radius, 0.01);
	float travelling_wave = sin(radius * 0.19 - effect_time * 4.8);
	float ripple_falloff = exp(-radius / 68.0) * near;
	vec2 bent = pixels * (1.0 - 0.12 * near * halo);
	bent += radial * travelling_wave * ripple_falloff * 5.2;
	bent.y += sin(pixels.x * 0.055 + effect_time * 2.3) * near * halo * 3.0;
	vec2 glimpse_uv = clamp(anchor + bent / room_size, vec2(0.0), vec2(1.0));
	vec3 glimpse = texture(screen_texture, glimpse_uv).rgb;
	vec3 closed = mix(dark, glimpse, reveal_mask * 0.96);
	closed += vec3(0.018, 0.11, 0.18) * halo * near;
	float caustic = pow(max(0.0, travelling_wave), 14.0);
	closed += vec3(0.025, 0.10, 0.15) * caustic * ripple_falloff * (0.45 + near * 0.55);
	float core = exp(-radius * radius / 70.0) * warp_active;
	closed += vec3(0.02, 0.16, 0.28) * core * (0.35 + near * 0.65);

	// Rotate around the slime's slice. The final sample exactly matches the room.
	float height = max(sin(openness * 1.5707963), 0.002);
	float paper_y = (screen.y - anchor.y) / height;
	float perspective = 1.0 + paper_y * 0.15 * veil;
	vec2 paper_uv = vec2(anchor.x + (screen.x - anchor.x) * perspective, anchor.y + paper_y);
	float inside = step(0.0, paper_uv.x) * step(paper_uv.x, 1.0) * step(0.0, paper_uv.y) * step(paper_uv.y, 1.0);
	vec3 paper = texture(screen_texture, clamp(paper_uv, vec2(0.0), vec2(1.0))).rgb;
	float opening = smoothstep(0.0, 0.065, openness);
	// Let the preview dissolve into the unfolding plane, avoiding a second map
	// remaining visible above and below its rotating edges.
	closed = mix(dark, closed, 1.0 - smoothstep(0.0, 0.14, openness));
	vec3 result = mix(closed, paper, opening * inside);
	float wave_width = max(3.0, fwidth(radius) * 2.0);
	float wave = exp(-pow((radius - pulse * 210.0) / wave_width, 2.0)) * (1.0 - pulse);
	result += vec3(0.16, 0.53, 0.68) * wave * step(0.001, pulse) * veil;
	result += vec3(0.05, 0.18, 0.24) * veil * opening * exp(-abs(pixels.y) / 4.0);
	COLOR = vec4(result, 1.0);
}
