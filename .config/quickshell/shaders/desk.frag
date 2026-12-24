#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float texel;
    vec2 size;
    vec2 origin;
    vec2 tip;
    vec4 box;
    vec4 soft;
    float show;
    float frame;
    float ring;
    float ripple;
};

const float GAP = 26.0;

float rounded(vec2 p, vec4 r, float radius) {
    vec2 lo = min(r.xy, r.zw), hi = max(r.xy, r.zw);
    vec2 half_ = (hi - lo) * 0.5;
    float k = min(radius, min(half_.x, half_.y));
    vec2 q = abs(p - (lo + hi) * 0.5) - half_ + k;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k;
}

// White over a black shade, premultiplied: it reads on a bright wallpaper too.
vec4 over(vec4 base, float white, float shade) {
    vec4 top = vec4(vec3(white), white + shade * (1.0 - white));
    return top + base * (1.0 - top.a);
}

void main() {
    vec2 p = origin + qt_TexCoord0 * size;

    float edge = rounded(p, box, 10.0);
    float toTip = length(p - tip);
    float inside = clamp(0.5 - edge / texel, 0.0, 1.0);
    float line = inside * smoothstep(-1.5, -0.5, edge);
    float glow = exp(-toTip / 260.0);
    vec4 col = over(vec4(0.0), (inside * (0.03 + 0.07 * glow) + line * (0.16 + 0.7 * glow)) * frame, 0.0);

    vec2 cell = (floor(p / GAP) + 0.5) * GAP;
    vec2 away = cell - tip;
    float far = length(away);
    float d = rounded(cell, soft, 10.0);
    float field = exp(-max(d, 0.0) / 48.0);
    float taken = smoothstep(5.0, -9.0, d);
    float crest = exp(-d * d / 500.0);
    float left = ripple > 0.0 ? smoothstep(ring - 12.0, ring + 24.0, far) : 1.0;
    float wave = ripple > 0.0 ? exp(-(far - ring) * (far - ring) / 1100.0) * sqrt(ripple) * field : 0.0;

    vec2 at = cell + away / max(far, 1.0) * wave * 7.0;
    float r = 0.8 + 0.7 * taken + 0.7 * crest * field + 1.5 * wave;
    float a = (0.2 * field + 0.42 * taken + 0.25 * crest) * left + 0.8 * wave;
    float dist = length(p - at) - r;
    float dot_ = clamp(0.5 - dist / texel, 0.0, 1.0);
    float halo = exp(-max(dist, 0.0) / 1.6) * 0.3;
    a = min(a, 1.0) * show;
    col = over(col, dot_ * a, halo * a);

    // Nothing may show at the edge of the drawn area.
    vec2 rim = min(p - origin, origin + size - p);
    fragColor = col * smoothstep(0.0, 40.0, min(rim.x, rim.y)) * qt_Opacity;
}
