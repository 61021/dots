#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float texel;
    vec2 size;
    vec2 from;
    vec2 tip;
    vec2 bend;
    float frame;
    float dim;
    float flash;
};

// The box with its two moving sides bowed by `bend`; its corners stay put.
float pane(vec2 p) {
    vec2 mid = (from + tip) * 0.5, half_ = abs(tip - from) * 0.5;
    vec2 u = clamp((p - mid) / max(half_, vec2(1.0)), -1.0, 1.0);
    vec2 side = clamp((p - from) / (tip - from + (step(0.0, tip - from) * 2.0 - 1.0) * 0.01), 0.0, 1.0);
    p -= bend * (1.0 - u.yx * u.yx) * side;
    float k = min(14.0, min(half_.x, half_.y));
    vec2 q = abs(p - mid) - half_ + k;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float d = pane(p);
    vec2 e = vec2(0.5, 0.0);
    float slope = length(vec2(pane(p + e.xy) - pane(p - e.xy), pane(p + e.yx) - pane(p - e.yx)));
    float edge = d / clamp(slope, 0.5, 2.0);

    float toTip = length(p - tip);
    float inside = clamp(0.5 - edge / texel, 0.0, 1.0);
    float line = inside * smoothstep(-1.75, -0.75, edge);
    float near = exp(-toTip / 240.0);
    float inner = exp(min(edge, 0.0) / 22.0) * inside;

    float light = (inside * (0.02 + 0.05 * near) + inner * (0.03 + 0.12 * near) + line * (0.2 + 0.7 * near)) * frame;
    light += flash * (0.5 * exp(-toTip * toTip / 160.0) + 0.16 * exp(-toTip / 34.0));
    light = min(light, 1.0);
    // The rest of the desktop falls back, most of all right around the pane.
    float shade = (1.0 - inside) * dim * (0.3 + 0.22 * exp(-max(edge, 0.0) / 46.0));
    fragColor = vec4(vec3(light), light + shade * (1.0 - light)) * qt_Opacity;
}
