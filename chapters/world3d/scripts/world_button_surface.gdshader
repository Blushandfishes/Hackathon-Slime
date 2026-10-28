shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D paint_texture : source_color, filter_nearest, repeat_disable;
uniform vec4 paint_rect = vec4(0.0, 0.0, 1.0, 1.0);
void fragment() {
    ALBEDO = texture(paint_texture, paint_rect.xy + UV * paint_rect.zw).rgb;
    ROUGHNESS = 1.0;
}
