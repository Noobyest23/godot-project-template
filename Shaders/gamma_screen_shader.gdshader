shader_type canvas_item;

uniform float gamma : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
    vec4 color = texture(screen_texture, SCREEN_UV);
    color.rgb = pow(color.rgb, vec3(1.0 / gamma));
    COLOR = color;
}