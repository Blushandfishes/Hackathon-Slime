shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D surface_texture : source_color, filter_nearest, repeat_enable;
uniform sampler2D top_edge_texture : source_color, filter_nearest, repeat_enable;
uniform bool moss_top = false;
uniform bool moss_edge = false;
uniform vec3 moss_color : source_color = vec3(0.569, 0.588, 0.424);
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
    vec3 painted = texture(surface_texture, UV).rgb;
    if (moss_edge && UV.y < 1.0) {
        painted = texture(top_edge_texture, UV).rgb;
    }
    if (moss_top) {
        // Preserve the supplied brush texture, using a moss rather than soil palette.
        float grain = dot(painted, vec3(0.299, 0.587, 0.114));
        painted = moss_color * (0.78 + grain * 0.48);
    }
    ALBEDO = painted * tint.rgb;
    ROUGHNESS = 1.0;
}
