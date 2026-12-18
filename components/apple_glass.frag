#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 uAccentColor;
    vec4 uTintColor;
    vec4 uRect;
    vec2 uScreenSize;
    vec2 uSize;
    float uRadius;
    float uHover;
    float uPressed;
    float uPopupFrost;
};

layout(binding = 1) uniform sampler2D uBackdrop;

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec3 sampleFrosted(vec2 uv, float spread) {
    // 9-tap soft optical diffusion kernel for readable text over busy wallpapers
    vec2 o1 = vec2(spread, 0.0);
    vec2 o2 = vec2(0.0, spread);
    vec2 d1 = vec2(spread * 0.72, spread * 0.72);
    vec2 d2 = vec2(spread * 0.72, -spread * 0.72);
    vec3 c = texture(uBackdrop, uv).rgb * 0.24;
    c += (texture(uBackdrop, uv + o1).rgb + texture(uBackdrop, uv - o1).rgb
        + texture(uBackdrop, uv + o2).rgb + texture(uBackdrop, uv - o2).rgb) * 0.12;
    c += (texture(uBackdrop, uv + d1).rgb + texture(uBackdrop, uv - d1).rgb
        + texture(uBackdrop, uv + d2).rgb + texture(uBackdrop, uv - d2).rgb) * 0.07;
    return c;
}

void main() {
    vec2 p = qt_TexCoord0 * uSize;
    vec2 halfSize = uSize * 0.5;
    vec2 pos = p - halfSize;
    float r = min(uRadius, min(halfSize.x, halfSize.y));

    float d = sdRoundedBox(pos, halfSize, r);
    float antialias = 1.0 - smoothstep(-0.75, 0.75, d);
    if (antialias <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float distToEdge = max(0.0, -d);

    // Outward SDF gradient direction
    vec2 q = abs(pos) - (halfSize - vec2(r));
    vec2 edgeDir;
    if (q.x > 0.0 && q.y > 0.0) {
        edgeDir = normalize(q) * sign(pos);
    } else if (q.x > q.y) {
        edgeDir = vec2(sign(pos.x), 0.0);
    } else {
        edgeDir = vec2(0.0, sign(pos.y));
    }

    // Liquid glass meniscus bevel: tight rim on pills & 64px arc cards so text center stays flat & glare-free
    float minDim = min(uSize.x, uSize.y);
    bool isSmallPill = minDim <= 48.0;
    bool isArcCard = minDim > 48.0 && minDim <= 100.0;
    float bevelW = isSmallPill
        ? clamp(minDim * 0.22, 5.0, 8.0)
        : (isArcCard
            ? clamp(minDim * 0.22, 10.0, 14.0)
            : clamp(min(r * 1.8, minDim * 0.28), 18.0, 38.0));
    float edgeT = 1.0 - clamp(distToEdge / bevelW, 0.0, 1.0);
    float lensCurve = pow(edgeT, (isSmallPill || isArcCard) ? 1.85 : 1.45);

    // 3D optical surface normal (flat in center, curving at bevel)
    float baseSlope = isSmallPill
        ? (0.85 + uHover * 0.15 - uPressed * 0.15)
        : (isArcCard
            ? (1.05 + uHover * 0.15 - uPressed * 0.15)
            : (1.55 + uHover * 0.20 - uPressed * 0.25));
    float slope = lensCurve * baseSlope;
    vec3 N = normalize(vec3(edgeDir * slope, sqrt(max(0.02, 1.0 - min(0.95, slope * slope * 0.55)))));
    vec3 V = vec3(0.0, 0.0, 1.0);

    // High-IOR Snell's Law refraction offset in screen UV space
    vec2 screenUV = clamp((uRect.xy + p) / max(vec2(1.0), uScreenSize), vec2(0.001), vec2(0.999));
    float refractScale = isSmallPill ? 7.0 : (isArcCard ? 14.0 : clamp(minDim * 0.16, 8.0, 56.0));
    vec2 refractPx = -edgeDir * lensCurve * (refractScale + uHover * (refractScale * 0.18));
    vec2 refractUV = refractPx / max(vec2(1.0), uScreenSize);

    // Creamy optical diffusion in core, razor-sharp lensing along the curved rim
    float coreBlur = mix(0.0075, 0.0004, lensCurve);

    // RGB chromatic dispersion (blue bends stronger than red at high IOR)
    vec2 uvR = clamp(screenUV + refractUV * 0.82, vec2(0.001), vec2(0.999));
    vec2 uvG = clamp(screenUV + refractUV * 1.00, vec2(0.001), vec2(0.999));
    vec2 uvB = clamp(screenUV + refractUV * 1.20, vec2(0.001), vec2(0.999));

    float colR = sampleFrosted(uvR, coreBlur).r;
    float colG = sampleFrosted(uvG, coreBlur).g;
    float colB = sampleFrosted(uvB, coreBlur).b;
    vec3 refracted = vec3(colR, colG, colB);

    // Adaptive vibrancy / saturation boost (+18% so glass never looks muddy)
    float luma = dot(refracted, vec3(0.2126, 0.7152, 0.0722));
    refracted = clamp(mix(vec3(luma), refracted, 1.18), 0.0, 1.0);

    // Pure crystal-clear glass tint on desktop; crisp frosted modal tint on overlay popups/HUDs
    float coreMask = 1.0 - lensCurve * 0.70;
    float crystalDarken = mix(0.10, 0.04, smoothstep(0.25, 0.75, luma)) * coreMask;
    float popupDarken = uPopupFrost * (1.0 - lensCurve * 0.22);
    float totalDarken = clamp(max(crystalDarken, popupDarken), 0.0, 0.88);
    vec3 tintTarget = mix(vec3(0.03, 0.04, 0.07), uTintColor.rgb, step(0.01, uPopupFrost));
    vec3 glassBody = mix(refracted, tintTarget, totalDarken);

    // Fresnel & anisotropic specular lighting (kept on the rim on popups/arc cards so text stays crisp)
    float popupSpecScale = mix(1.0, 0.45, step(0.01, uPopupFrost));
    float specAtten = mix(1.0, 0.65, smoothstep(0.40, 0.85, luma)) * popupSpecScale;
    float fresnel = pow(clamp(1.0 - N.z, 0.0, 1.0), 2.8);
    vec3 L1 = normalize(vec3(-0.30, -0.82, 0.49));
    vec3 H1 = normalize(L1 + V);
    float NdotH1 = max(0.0, dot(N, H1));
    float specSharp = pow(NdotH1, 96.0) * (0.50 + uHover * 0.18) * specAtten;
    float specSoft = pow(NdotH1, 28.0) * (0.14 + uHover * 0.07) * specAtten;

    // Opposite-side Total Internal Reflection (caustic band inside the bevel)
    vec3 L2 = normalize(vec3(0.30, 0.80, 0.52));
    vec3 H2 = normalize(L2 + V);
    float NdotH2 = max(0.0, dot(N, H2));
    float causticBand = smoothstep(0.12, 0.55, edgeT) * (1.0 - smoothstep(0.75, 1.0, edgeT));
    float causticScale = (isSmallPill || isArcCard) ? 0.40 : (uPopupFrost > 0.01 ? 0.55 : 1.0);
    float internalCaustic = (pow(NdotH2, 28.0) * 0.34 + causticBand * fresnel * 0.24) * causticScale;

    // Crisp 1px outer glass rim
    float outerRim = smoothstep(1.3, 0.25, distToEdge) * (0.24 + 0.30 * max(0.0, dot(N.xy, L1.xy)));

    vec3 finalColor = glassBody;
    finalColor += uAccentColor.rgb * (fresnel * 0.14 + internalCaustic * 0.22);
    finalColor += vec3(1.0) * (specSoft + specSharp + internalCaustic * 0.55 + outerRim);

    fragColor = vec4(clamp(finalColor, 0.0, 1.0) * antialias, antialias) * qt_Opacity;
}
