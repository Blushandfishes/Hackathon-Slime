shader_type spatial;
render_mode unshaded;

uniform sampler2D original_atlas : source_color, filter_nearest, repeat_disable;
uniform float blink = 0.0;
uniform float hue_shift = 0.0;
varying vec3 face_normal;

vec3 rgb_to_hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
    vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void vertex() {
    face_normal = NORMAL;
}

void fragment() {
    vec3 color = COLOR.rgb;
    if (face_normal.z > 0.5) {
        // Frame 0 and frame 3 use the identical original outline and pixel grid.
        vec2 atlas_uv = (vec2(6.0 + 96.0 * step(0.5, blink), 8.0) + UV * vec2(20.0, 18.0)) / vec2(192.0, 32.0);
        color = texture(original_atlas, atlas_uv).rgb;
    }
    vec3 hsv = rgb_to_hsv(color);
    hsv.x = fract(hsv.x + hue_shift);
    ALBEDO = hsv_to_rgb(hsv);
}
