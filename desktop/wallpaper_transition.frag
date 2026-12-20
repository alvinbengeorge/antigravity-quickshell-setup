#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uProgress;
    float uMode;
    vec2 uResolution;
    vec4 uAccentColor;
};

layout(binding = 1) uniform sampler2D uFrom;
layout(binding = 2) uniform sampler2D uTo;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float valueNoise(vec2 uv) {
    vec2 i = floor(uv);
    vec2 f = fract(uv);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 uv) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * valueNoise(uv);
        uv *= 2.03;
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0;
    float p = clamp(uProgress, 0.0, 1.0);
    int mode = int(uMode + 0.5);
    vec4 col = vec4(0.0);

    if (mode == 0) {
        // 0: Liquid Ripple from center
        float aspect = max(0.01, uResolution.x / max(1.0, uResolution.y));
        vec2 centered = (uv - 0.5) * vec2(aspect, 1.0);
        float dist = length(centered);
        float maxRadius = length(vec2(0.5 * aspect, 0.5)) + 0.18;
        float radius = p * maxRadius;
        float band = 0.14;

        float wave = exp(-pow((dist - radius) / 0.065, 2.0)) * sin((dist - radius) * 42.0);
        vec2 dir = dist > 0.0001 ? centered / dist : vec2(0.0);
        vec2 offset = dir * wave * 0.022 * (1.0 - p * 0.65);

        vec4 cFrom = texture(uFrom, clamp(uv + offset, 0.0, 1.0));
        vec4 cTo = texture(uTo, clamp(uv - offset * 0.6, 0.0, 1.0));

        float mask = 1.0 - smoothstep(radius - band, radius + 0.02, dist);
        float crest = smoothstep(0.0, 1.0, exp(-pow((dist - radius) / 0.035, 2.0))) * (1.0 - p);
        col = mix(cFrom, cTo, mask);
        col.rgb += uAccentColor.rgb * crest * 0.16;
    } else if (mode == 1) {
        // 1: Diagonal Soft Wipe
        float sweep = uv.x * 0.72 + uv.y * 0.28;
        float edge = p * 1.24 - 0.12;
        float mask = 1.0 - smoothstep(edge - 0.09, edge + 0.09, sweep);
        float glow = exp(-pow((sweep - edge) / 0.035, 2.0)) * sin(p * 3.14159);
        vec4 cFrom = texture(uFrom, uv);
        vec4 cTo = texture(uTo, uv);
        col = mix(cFrom, cTo, mask);
        col.rgb += uAccentColor.rgb * glow * 0.18;
    } else if (mode == 2) {
        // 2: Zoom-Blur Crossfade
        vec2 dir = uv - 0.5;
        float blurAmt = sin(p * 3.14159) * 0.035;
        vec4 cFrom = vec4(0.0);
        vec4 cTo = vec4(0.0);
        for (int i = 0; i < 5; i++) {
            float fi = float(i) / 4.0;
            vec2 uvF = clamp(0.5 + dir * (1.0 - p * 0.12 - fi * blurAmt), 0.0, 1.0);
            vec2 uvT = clamp(0.5 + dir * (1.08 - p * 0.08 + fi * blurAmt), 0.0, 1.0);
            cFrom += texture(uFrom, uvF);
            cTo += texture(uTo, uvT);
        }
        cFrom *= 0.2;
        cTo *= 0.2;
        col = mix(cFrom, cTo, smoothstep(0.15, 0.85, p));
    } else if (mode == 3) {
        // 3: Organic Noise Dissolve / Ember Burn
        float n = fbm(uv * 5.5);
        float thresh = p * 1.18 - 0.09;
        float mask = 1.0 - smoothstep(thresh - 0.06, thresh + 0.06, n);
        float ember = smoothstep(thresh - 0.08, thresh, n) * (1.0 - smoothstep(thresh, thresh + 0.05, n));
        vec4 cFrom = texture(uFrom, uv);
        vec4 cTo = texture(uTo, uv);
        col = mix(cFrom, cTo, mask);
        col.rgb += mix(uAccentColor.rgb, vec3(1.0, 0.65, 0.25), 0.4) * ember * 0.45 * sin(p * 3.14159);
    } else if (mode == 5) {
        // 5: Liquid Ink Bleed (domain-warped FBM tendrils + wet rim pooling)
        float aspect = max(0.01, uResolution.x / max(1.0, uResolution.y));
        vec2 centered = (uv - 0.5) * vec2(aspect, 1.0);
        float dist = length(centered);
        float maxRadius = length(vec2(0.5 * aspect, 0.5));

        vec2 pUv = uv * vec2(aspect, 1.0);
        vec2 q = vec2(
            fbm(pUv * 2.8 + vec2(1.7, 9.2)),
            fbm(pUv * 2.8 + vec2(8.3, 2.8))
        );
        float inkNoise = fbm(pUv * 3.6 + q * 2.2);

        // Organic ink field expanding from center with curling tendrils
        float field = dist + (inkNoise - 0.5) * 0.58;
        float edge = p * (maxRadius + 0.42) - 0.18;

        // Crisp-yet-feathered ink bleed mask
        float mask = 1.0 - smoothstep(edge - 0.045, edge + 0.025, field);

        // Subtle wet-paper displacement along the advancing front
        float frontBand = exp(-pow((field - edge) / 0.075, 2.0)) * sin(p * 3.14159);
        vec2 flowDir = (q - 0.5) * 2.0;
        vec2 offset = flowDir * 0.026 * frontBand;

        vec4 cFrom = texture(uFrom, clamp(uv + offset * 0.7, 0.0, 1.0));
        vec4 cTo = texture(uTo, clamp(uv - offset, 0.0, 1.0));

        // Dark ink pooling right at the outer ridge + subtle theme accent sheen
        float outerPool = smoothstep(edge - 0.015, edge + 0.018, field) * (1.0 - smoothstep(edge + 0.018, edge + 0.068, field));
        float innerSheen = smoothstep(edge - 0.075, edge - 0.018, field) * (1.0 - smoothstep(edge - 0.018, edge + 0.012, field));
        float env = sin(p * 3.14159);

        col = mix(cFrom, cTo, mask);
        col.rgb = mix(col.rgb, col.rgb * 0.42, outerPool * 0.65 * env);
        col.rgb += uAccentColor.rgb * innerSheen * 0.24 * env;
    } else {
        // 4: Smooth Fade
        col = mix(texture(uFrom, uv), texture(uTo, uv), p);
    }

    fragColor = col * qt_Opacity;
}
