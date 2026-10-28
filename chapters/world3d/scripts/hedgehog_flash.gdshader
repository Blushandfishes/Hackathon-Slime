shader_type canvas_item;
varying vec4 vertex_color;
void vertex() { vertex_color = COLOR; }
void fragment() { COLOR = vec4(vec3(1.0), texture(TEXTURE, UV).a) * vertex_color; }
