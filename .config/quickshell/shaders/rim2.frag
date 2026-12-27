#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    float texel;
    float tight;
    vec2 size;
};

float box(vec2 p) {
    vec2 q = abs(p - size * 0.5) - size * 0.5 + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = box(p);
    vec2 e = vec2(0.5, 0.0);
    vec2 n = vec2(box(p + e.xy) - box(p - e.xy), box(p + e.yx) - box(p - e.yx));
    n /= max(length(n), 0.001);
    float facing = dot(n, vec2(-0.7071, -0.7071));
    float lit = 0.07 + 0.55 * pow(max(facing, 0.0), tight) + 0.34 * pow(max(-facing, 0.0), tight);
    float a = clamp(0.5 - d / texel, 0.0, 1.0) * smoothstep(-1.5, -0.4, d) * lit;
    fragColor = vec4(a) * qt_Opacity;
}
