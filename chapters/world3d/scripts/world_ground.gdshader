shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D soil_texture : source_color, filter_nearest, repeat_enable;
uniform sampler2D stone_texture : source_color, filter_nearest, repeat_enable;
uniform vec3 moss_color : source_color = vec3(0.569, 0.588, 0.424);
varying vec3 world_position;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    // World coordinates keep the soil still when the original slice floor follows the player.
    vec2 uv = world_position.xz / 3.0;
    vec3 soil = texture(soil_texture, uv).rgb;
    float grain = dot(soil, vec3(0.299, 0.587, 0.114));
    float patches = smoothstep(-0.25, 0.65, sin(world_position.x * .31) * sin(world_position.z * .24));
    vec3 grass = moss_color * (0.84 + grain * 0.28);
    vec3 dirt = soil * vec3(.88, .91, .87);
    ALBEDO = mix(grass, dirt, patches * .32);
    ROUGHNESS = 1.0;
}
