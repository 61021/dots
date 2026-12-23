#version 440
// A drop leaving a button: the button's shape and the card's, joined by a neck
// as thick as `neck`; `free` is how far the card has taken its own colour. Only what lies outside the button is drawn.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float neck;
    float srcRadius;
    float cardRadius;
    float free;
    vec2 size;
    vec4 src;
    vec4 card;
    vec4 srcFill;
    vec4 srcEdge;
    vec4 cardFill;
    vec4 cardEdge;
};

float box(vec2 p, vec4 r, float radius) {
    vec2 half_ = r.zw * 0.5;
    radius = min(radius, min(half_.x, half_.y));
    vec2 q = abs(p - r.xy - half_) - half_ + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float a = box(p, src, srcRadius);
    float b = box(p, card, cardRadius);
    // The button swells only at its lower edge; its top and sides never move.
    float k = max(0.001, neck * smoothstep(src.y + src.w - srcRadius, src.y + src.w + 8.0, p.y));
    float h = max(k - abs(a - b), 0.0) / k;
    float d = min(a, b) - h * h * h * k / 6.0;

    float aa = max(fwidth(d), 0.001) * 0.5;
    float body = 1.0 - smoothstep(-aa, aa, d);
    float edge = body * smoothstep(-1.0 - aa, -1.0 + aa, d);
    float shown = smoothstep(0.0, 1.0, a - d) * smoothstep(-1.75, -0.75, a);

    float away = mix(smoothstep(0.0, 26.0, a), 1.0, free);
    vec4 fill = mix(srcFill, cardFill, away);
    vec4 line = mix(srcEdge, cardEdge, away);
    // Qt hands colours over premultiplied.
    vec3 rgb = fill.rgb * (1.0 - edge * line.a) + line.rgb * edge;
    fragColor = vec4(rgb, 1.0) * body * shown * qt_Opacity;
}
