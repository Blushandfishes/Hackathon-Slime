shader_type spatial;
render_mode unshaded, blend_mix, cull_back;

uniform sampler2D stone_texture : source_color, filter_nearest, repeat_enable;
uniform vec3 metal_color : source_color = vec3(0.36, 0.39, 0.31);
uniform vec3 edge_color : source_color = vec3(0.61, 0.59, 0.43);
uniform float base_y = -1.5;
uniform float top_y = 12.5;
uniform bool runs_along_z = false;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    float horizontal = abs(world_normal.x) > abs(world_normal.z) ? world_position.z : world_position.x;
    // 0.5-unit cells with 0.06-unit bars leave openings smaller than the 0.9-unit slime.
    // Keep the complete barrier legible without hiding the player behind a tall opaque wall.
    vec2 cell = abs(fract(vec2(horizontal, world_position.y - base_y) / 0.5) - 0.5);
    float wire = step(0.44, max(cell.x, cell.y));
    float post = step(0.478, abs(fract(horizontal / 3.0) - 0.5));
    float rail = max(1.0 - step(0.12, world_position.y - base_y - 0.25), step(top_y - 0.12, world_position.y));
    float frame = max(post, rail);
    ALBEDO = mix(metal_color, edge_color, frame * 0.4);
    ALPHA = max(wire * 0.68, frame * 0.78);
    bool end_post = runs_along_z ? abs(world_normal.z) > 0.9 : abs(world_normal.x) > 0.9;
    if (world_position.y < base_y + 0.25 || end_post || abs(world_normal.y) > 0.9) {
        ALBEDO = texture(stone_texture, UV).rgb * 0.85;
        ALPHA = 1.0;
    }
}
