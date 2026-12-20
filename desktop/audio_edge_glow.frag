#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uBass;
    float uLowMid;
    float uMid;
    float uTreble;
    float uStyleMode;   // 0=flat, 1=plastic, 2=glass, 3=material
    vec2 uResolution;
    vec4 uAccentA;
    vec4 uAccentB;
};

void main() {
    vec2 uv = qt_TexCoord0;

    // Distance upward from bottom screen bezel (0.0 at bottom, 1.0 at top of overlay)
    float d = clamp(1.0 - uv.y, 0.0, 1.0);

    // Taper smoothly toward left/right edges so it feels like a sweeping bottom ribbon
    float sideFade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);

    // Gentle FFT energy envelope
    float energy = clamp(uBass * 0.60 + uLowMid * 0.45 + uMid * 0.35 + uTreble * 0.25, 0.0, 1.4);
    float drive = 0.22 + energy;

    // Smooth horizontal traveling waves along the bottom edge
    float wave1 = 0.5 + 0.5 * sin(uv.x * 6.28318 * 1.15 - uTime * 1.15 + uBass * 1.0);
    float wave2 = 0.5 + 0.5 * cos(uv.x * 6.28318 * 2.10 + uTime * 0.85 - uLowMid * 1.4);
    float wave3 = 0.5 + 0.5 * sin(uv.x * 6.28318 * 3.40 - uTime * 1.85 + uMid * 1.6);

    // Height profile modulated gently by bass + waves
    float baseH = 0.34 + uBass * 0.42 + uLowMid * 0.16;
    if (uStyleMode < 0.5) {
        baseH *= 0.62; // Flat: sleek low strip
    } else if (uStyleMode > 2.5) {
        baseH *= 1.12; // Material: lush expressive swell
    }
    float localH = baseH * (0.64 + 0.36 * wave1 + 0.22 * wave2) * (0.55 + 0.45 * sideFade);

    // Soft exponential upward glow + crisp luminous rim right at the bottom bezel
    float glow = exp(-d / max(0.08, localH * 0.52));
    float rim = exp(-d / (0.065 + uTreble * 0.055));

    // Strictly obey the active theme colors, lifting luminance slightly so dark themes remain visible
    vec3 colA = max(uAccentA.rgb, vec3(0.06));
    vec3 colB = max(uAccentB.rgb, vec3(0.06));
    float lumA = dot(colA, vec3(0.299, 0.587, 0.114));
    float lumB = dot(colB, vec3(0.299, 0.587, 0.114));
    if (lumA < 0.32) colA = mix(colA, vec3(1.0), 0.32 - lumA);
    if (lumB < 0.32) colB = mix(colB, vec3(1.0), 0.32 - lumB);

    vec3 ribbonColor = mix(colA, colB, wave1 * 0.70 + wave2 * 0.30);
    // Bright theme-tinted crest along the wave peak so it reads cleanly on any wallpaper
    vec3 rimColor = mix(ribbonColor, mix(colA, vec3(1.0), 0.48), 0.40 + wave3 * 0.25 + uTreble * 0.25);

    // Balanced sweet-spot intensity (unmistakably visible, never overpowering)
    float glowAlpha = glow * (0.28 + 0.42 * drive) * (0.60 + 0.40 * wave1) * (0.35 + 0.65 * sideFade);
    float rimAlpha = rim * (0.42 + 0.46 * clamp(uTreble + uBass * 0.55, 0.0, 1.0)) * (0.30 + 0.70 * sideFade);

    if (uStyleMode < 0.5) {
        // Flat: minimal crisp bottom line
        glowAlpha *= 0.42;
        rimAlpha *= 0.90;
    } else if (uStyleMode > 1.5 && uStyleMode < 2.5) {
        // Glass: ethereal luminous wash
        glowAlpha *= 0.92;
        rimAlpha *= 0.95;
    }

    // Softly fade to zero before the top of the overlay
    float topFade = 1.0 - smoothstep(0.65, 1.0, d);
    float finalAlpha = clamp((glowAlpha * topFade + rimAlpha) * qt_Opacity, 0.0, 0.85);

    vec3 finalRgb = ribbonColor * (glowAlpha * topFade) + rimColor * rimAlpha;
    fragColor = vec4(finalRgb * qt_Opacity, finalAlpha);
}
