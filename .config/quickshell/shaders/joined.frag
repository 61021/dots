#version 440
// A button and the card hanging from it as one outline: the button is a tab, and where its
// sides meet the card's top the corner curves inward by up to `fillet`.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float tabRadius;
    float cardRadius;
    float fillet;
    float blend;
    vec2 size;
    vec4 tab;
    vec4 card;
    vec4 tabFill;
    vec4 cardFill;
    vec4 line;
};

float box(vec2 p, vec4 r, float radius) {
    vec2 h = r.zw * 0.5;
    radius = min(radius, min(h.x, h.y));
    vec2 q = abs(p - r.xy - h) - h + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    // How far the card reaches past the tab on this side; the shoulder's two curves share it.
    bool right = p.x > tab.x + tab.z * 0.5;
    float reach = max(0.0, right ? card.x + card.z - tab.x - tab.z : tab.x - card.x);
    bool top = p.y < card.y + card.w * 0.5;
    float a = box(p, tab, tabRadius);
    float b = box(p, card, top ? min(cardRadius, reach * 0.5) : cardRadius);
    float r = min(fillet, reach * 0.5);
    float d = min(a, b);
    // Only where there is a corner: along a straight side it would thin the line.
    if (r > 0.01) d = max(r, d) - length(max(vec2(r - a, r - b), 0.0));

    float aa = max(fwidth(d), 0.001) * 0.5;
    aa = min(aa, 0.5);
    float body = 1.0 - smoothstep(-aa, aa, d);
    float edge = smoothstep(-1.0 - aa, -1.0 + aa, d);
    // Qt hands colours over premultiplied.
    vec3 rgb = mix(tabFill.rgb, cardFill.rgb, blend) * (1.0 - edge * line.a) + line.rgb * edge;
    fragColor = vec4(rgb, 1.0) * body * qt_Opacity;
}
