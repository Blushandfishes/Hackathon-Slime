shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform sampler2D soil_texture : source_color, filter_nearest, repeat_enable;
uniform sampler2D edge_texture : source_color, filter_nearest, repeat_enable;
varying vec3 world_position;
void vertex() { world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    float depth = max(0.0, -1.5 - world_position.y);
    vec3 soil = texture(soil_texture, vec2(world_position.x / 3.0, depth / 3.0)).rgb;
    vec3 edge = texture(edge_texture, vec2(world_position.x / 3.0, depth / 3.0)).rgb;
    ALBEDO = mix(edge, soil, step(3.0, depth)) * mix(1.0, .65, smoothstep(3.0, 12.0, depth));
    ROUGHNESS = 1.0;
}
