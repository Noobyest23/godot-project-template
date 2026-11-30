shader_type canvas_item;

uniform int mode : hint_range(0, 5) = 0; // 0: None, 1: Protanopia, 2: Deuteranopia, 3: Tritanopia, 4: Achromatopsia, 5: High Contrast
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

// Colorblind transformation matrices (Brettel et al. standard simulation)
const mat3 PROTANOPIA_MAT = mat3(
    vec3(0.56667, 0.43333, 0.0),
    vec3(0.55833, 0.44167, 0.0),
    vec3(0.0,     0.24167, 0.75833)
);

const mat3 DEUTERANOPIA_MAT = mat3(
    vec3(0.625, 0.375, 0.0),
    vec3(0.70,  0.30,  0.0),
    vec3(0.0,   0.30,  0.70)
);

const mat3 TRITANOPIA_MAT = mat3(
    vec3(0.95, 0.05,  0.0),
    vec3(0.0,  0.433, 0.567),
    vec3(0.0,  0.475, 0.525)
);

void fragment() {
    vec4 orig = texture(screen_texture, SCREEN_UV);
    vec3 rgb = orig.rgb;
    vec3 filtered = rgb;

    if (mode == 1) {
        // Protanopia
        filtered = rgb * PROTANOPIA_MAT;
    } else if (mode == 2) {
        // Deuteranopia
        filtered = rgb * DEUTERANOPIA_MAT;
    } else if (mode == 3) {
        // Tritanopia
        filtered = rgb * TRITANOPIA_MAT;
    } else if (mode == 4) {
        // Achromatopsia / Grayscale
        float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
        filtered = vec3(lum);
    } else if (mode == 5) {
        // High Contrast
        filtered = (rgb - vec3(0.5)) * 1.5 + vec3(0.5);
    }

    COLOR = vec4(mix(rgb, clamp(filtered, 0.0, 1.0), intensity), orig.a);
}
