shader_type canvas_item;
render_mode unshaded;

uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float zoom_amount = 1.65;
uniform float reveal_strength : hint_range(0.0, 1.0) = 0.0;
uniform float clock_time = 0.0;
uniform float pulse_time = -1.0;
uniform vec2 hinge_uv = vec2(0.5125, 0.5194);

void fragment() {
	vec3 background = vec3(0.027451, 0.043137, 0.062745);
	vec2 delta = UV - hinge_uv;
	float zoom = max(zoom_amount, 1.0);
	float amount = clamp(reveal_strength, 0.0, 1.0);
	vec3 result = background;
	if (opening > 0.001) {
		// Orthographic rotation of the room around the slime's horizontal slice.
		// The hinge never moves; only distances above and below it expand.
		vec2 source_uv = hinge_uv + delta / vec2(zoom, zoom * opening);
		float inside = step(0.0, source_uv.y) * step(source_uv.y, 1.0);
		vec3 room = texture(TEXTURE, clamp(source_uv, vec2(0.001), vec2(0.999))).rgb;
		float settle = 1.0 - smoothstep(0.20, 0.92, opening);
		float edge = min(source_uv.y, 1.0 - source_uv.y);
		float edge_light = exp(-max(edge, 0.0) * 34.0) * settle;
		room *= mix(vec3(0.75, 0.90, 1.08), vec3(1.0), opening);
		room += vec3(0.16, 0.37, 0.50) * edge_light * 0.20;
		result = mix(background, room, inside);
	} else if (amount > 0.001) {
		// The glimpse samples the same room, through a feathered refracting lens.
		vec2 radius = vec2(0.075 + amount * 0.19, 0.025 + amount * 0.25);
		float distance = length(delta / radius);
		float window = 1.0 - smoothstep(0.35, 1.0, distance);
		float local_strength = amount * (1.0 - smoothstep(0.0, 1.25, distance));
		vec2 displaced = delta / zoom;
		displaced.x += sin(delta.y * 23.0 + clock_time * 1.7) * 0.013 * local_strength;
		displaced.y /= mix(0.18, 0.9, amount);
		displaced.y += sin(length(delta) * 42.0 - clock_time * 3.1)
			* sin(delta.x * 16.0) * 0.019 * local_strength;
		vec2 source_uv = hinge_uv + displaced;
		float inside = step(0.0, source_uv.x) * step(source_uv.x, 1.0)
			* step(0.0, source_uv.y) * step(source_uv.y, 1.0);
		vec3 room = texture(TEXTURE, clamp(source_uv, vec2(0.001), vec2(0.999))).rgb;
		room *= vec3(0.72, 0.92, 1.15);
		result = mix(background, room, window * amount * inside * 0.92);
	}
	COLOR = vec4(result, 1.0);
}
