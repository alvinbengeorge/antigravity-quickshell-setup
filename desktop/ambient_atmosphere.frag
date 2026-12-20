#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uMode; // 0 = aurora, 1 = rain, 2 = motes
    vec2 uResolution;
    vec4 uAccentA;
    vec4 uAccentB;
};

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = uTime;
    int mode = int(uMode + 0.5);
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    if (mode == 0) {
        // 0: Soft Aurora ribbons across upper sky
        float yFade = smoothstep(0.75, 0.05, uv.y) * smoothstep(0.0, 0.14, uv.y);
        float w1 = sin(uv.x * 5.0 + t * 0.25 + noise(vec2(uv.x * 2.5, t * 0.12)) * 3.0) * 0.12 + 0.28;
        float w2 = sin(uv.x * 7.2 - t * 0.18 + noise(vec2(uv.x * 3.2, t * 0.09 + 7.0)) * 2.8) * 0.10 + 0.36;
        float band1 = exp(-pow((uv.y - w1) / 0.14, 2.0));
        float band2 = exp(-pow((uv.y - w2) / 0.12, 2.0));
        col = uAccentA.rgb * band1 * 0.65 + uAccentB.rgb * band2 * 0.55;
        alpha = clamp((band1 * 0.20 + band2 * 0.16) * yFade, 0.0, 0.30);
    } else if (mode == 1) {
        // 1: Diagonal subtle rain streaks (3 depth layers)
        float aspect = uResolution.x / max(1.0, uResolution.y);
        vec2 p = vec2(uv.x * aspect, uv.y);
        float rain = 0.0;
        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            float scale = 28.0 + fi * 18.0;
            float speed = 2.6 + fi * 1.1;
            vec2 rp = p * vec2(scale, scale * 0.18);
            rp.x += rp.y * 0.55;
            rp.y -= t * speed;
            vec2 id = floor(rp);
            vec2 f = fract(rp);
            float n = hash21(id + fi * 13.7);
            float streak = step(0.92, n) * smoothstep(0.50, 0.45, abs(f.x - 0.5)) * smoothstep(0.0, 0.35, f.y) * smoothstep(1.0, 0.65, f.y);
            rain += streak * (0.35 - fi * 0.08);
        }
        col = mix(vec3(0.80, 0.90, 1.0), uAccentA.rgb, 0.25);
        alpha = clamp(rain * 0.48, 0.0, 0.32);
    } else {
        // 2: Floating warm/accent dust motes (fireflies)
        float aspect = uResolution.x / max(1.0, uResolution.y);
        vec2 p = vec2(uv.x * aspect, uv.y) * 9.0;
        vec2 id = floor(p);
        vec2 f = fract(p) - 0.5;
        float glow = 0.0;
        vec3 mCol = uAccentA.rgb;
        for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                vec2 g = vec2(float(dx), float(dy));
                vec2 cell = id + g;
                float h = hash21(cell);
                if (h < 0.65) continue;
                float h2 = hash21(cell + 17.3);
                vec2 pos = g + vec2(sin(t * (0.35 + h * 0.4) + h * 6.28), cos(t * (0.28 + h2 * 0.35) + h2 * 6.28)) * 0.32;
                float d = length(f - pos);
                float pulse = 0.5 + 0.5 * sin(t * (1.0 + h2 * 1.6) + h * 10.0);
                float speck = exp(-d * 18.0) * pulse;
                glow += speck;
                if (h2 > 0.5) mCol = mix(uAccentA.rgb, uAccentB.rgb, h2);
            }
        }
        col = mCol * 1.15;
        alpha = clamp(glow * 0.45, 0.0, 0.55);
    }

    fragColor = vec4(col * alpha, alpha) * qt_Opacity;
}
