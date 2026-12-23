#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float bezel;
    float depth;
    float cap;
    float tint;
    float texel;
    vec2 size;
    vec2 origin;
    vec2 back;
};
layout(binding = 1) uniform sampler2D sharp;
layout(binding = 2) uniform sampler2D soft;

float box(vec2 p) {
    vec2 q = abs(p - size * 0.5) - size * 0.5 + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}
// How far a ray lands from straight down, for glass of index n at this slope and thickness.
float bend(float slope, float thick, float n) {
    float a = atan(slope);
    return tan(a - asin(sin(a) / n)) * thick;
}
vec3 look(vec2 p, float blurry) {
    vec2 uv = clamp((origin + p) / back, vec2(0.001), vec2(0.999));
    return mix(texture(sharp, uv).rgb, texture(soft, uv).rgb, blurry);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = box(p);
    float aa = texel;
    float cover = clamp(0.5 - d / aa, 0.0, 1.0);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(box(p + e.xy) - box(p - e.xy), box(p + e.yx) - box(p - e.yx));
    n /= max(length(n), 0.001);

    // A rounded edge `bezel` wide, flat inside it.
    float u = 1.0 - clamp(-d / bezel, 0.0, 1.0);
    float k = max(1.0 - u * u * u * u, 0.0001);
    float h = pow(k, 0.25);
    float slope = min(u * u * u / pow(k, 0.75), 5.0) * depth / bezel;
    float thick = depth * (h + 0.8);
    float blurry = mix(1.0, 0.5, smoothstep(0.0, 1.0, u));
    // Each colour bends a little differently: the faint fringe at the edge.
    vec3 c = vec3(look(p - n * bend(slope, thick, 1.44), blurry).r,
                  look(p - n * bend(slope, thick, 1.50), blurry).g,
                  look(p - n * bend(slope, thick, 1.56), blurry).b);

    // Richer colour, then a ceiling on brightness so white text always reads.
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = max(mix(vec3(l), c, 1.5), 0.0);
    l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.001);
    c *= cap * (1.0 - exp(-l / cap)) / l;
    c = mix(c, vec3(0.0), tint);

    // Light from the top left: a bright rim there, a weaker one where it leaves.
    float facing = dot(n, vec2(-0.7071, -0.7071));
    float lit = 0.07 + 0.55 * pow(max(facing, 0.0), 4.0) + 0.34 * pow(max(-facing, 0.0), 4.0);
    float rim = smoothstep(-1.5, -0.4, d);
    c += rim * lit;
    c += u * u * 0.05 * (0.5 - 0.5 * n.y);

    fragColor = vec4(min(c, 1.0), 1.0) * cover * qt_Opacity;
}
