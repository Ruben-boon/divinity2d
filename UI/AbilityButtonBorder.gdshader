shader_type canvas_item;

// Border settings
uniform vec4 border_color : source_color = vec4(0.9, 0.8, 0.5, 1.0);
uniform float border_width : hint_range(0.0, 0.1) = 0.05;
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float noise_scale : hint_range(1.0, 20.0) = 8.0;
uniform float corner_radius : hint_range(0.0, 0.5) = 0.15;

// Simple noise function
float random(vec2 st) {
    return fract(sin(dot(st.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

// Smooth noise
float noise(vec2 st) {
    vec2 i = floor(st);
    vec2 f = fract(st);

    float a = random(i);
    float b = random(i + vec2(1.0, 0.0));
    float c = random(i + vec2(0.0, 1.0));
    float d = random(i + vec2(1.0, 1.0));

    vec2 u = f * f * (3.0 - 2.0 * f);

    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

// Rounded rectangle SDF
float rounded_rect_sdf(vec2 uv, float radius) {
    vec2 centered = abs(uv - 0.5);
    vec2 corner_dist = centered - vec2(0.5 - radius);
    corner_dist = max(corner_dist, 0.0);
    return length(corner_dist) - radius;
}

void fragment() {
    vec2 uv = UV;
    vec4 tex_color = texture(TEXTURE, uv);

    // Calculate rounded rectangle mask
    float sdf = rounded_rect_sdf(uv, corner_radius);
    float corner_mask = smoothstep(0.005, -0.005, sdf);

    // Calculate distance from edge
    float dist_from_edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));

    // Add noise - varies the border width
    float noise_val = noise(uv * noise_scale);
    float varied_border_width = border_width * (1.0 + (noise_val - 0.5) * roughness);

    // Create border with varying width (makes both edges irregular)
    float border_mask = smoothstep(varied_border_width - 0.005, varied_border_width + 0.005, dist_from_edge);

    // Border strength
    float border_strength = 1.0 - border_mask;

    // Mix border on top of texture
    vec3 final_color = mix(tex_color.rgb, border_color.rgb, border_strength);
    float final_alpha = max(tex_color.a, border_strength * border_color.a);

    // Apply corner rounding
    final_alpha *= corner_mask;

    COLOR = vec4(final_color, final_alpha);
}
