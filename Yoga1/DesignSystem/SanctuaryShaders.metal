#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Soft organic silk/aurora wave modulated over the backdrop.
[[ stitchable ]] half4 sanctuaryAurora(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    half4 tintPrimary,
    half4 tintSecondary,
    float intensity
) {
    float2 uv = position / max(size, float2(1.0));
    float waveA = sin(uv.x * 3.1 + time * 0.45 + cos(uv.y * 2.4 - time * 0.25));
    float waveB = cos(uv.y * 2.8 - time * 0.35 + sin(uv.x * 2.0 + time * 0.3));
    float blend = clamp(0.5 + 0.28 * (waveA + waveB), 0.0, 1.0);
    half4 aurora = mix(tintPrimary, tintSecondary, half(blend));
    return mix(currentColor, aurora, half(clamp(intensity, 0.0, 0.45)) * currentColor.a);
}

/// Diagonal metallic/iridescent foil sweep for 3D cards and unlocked trophy medals.
[[ stitchable ]] half4 specularFoil(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    float intensity
) {
    if (currentColor.a <= half(0.01)) {
        return currentColor;
    }
    float2 uv = position / max(size, float2(1.0));
    float diag = uv.x * 0.8 + uv.y * 0.6;
    float sweepPos = fract(time * 0.18) * 2.0 - 0.3;
    float band = exp(-pow((diag - sweepPos) * 7.5, 2.0));
    float rim = smoothstep(0.35, 0.95, length(uv - float2(0.5)));
    half highlight = half(clamp((band * 0.65 + rim * 0.15) * intensity, 0.0, 0.75));
    return half4(currentColor.rgb + highlight * currentColor.a, currentColor.a);
}

/// Gentle water-surface shimmer plus interactive touch ripples for floating 3D Sanctuary dioramas.
[[ stitchable ]] float2 waterRipple(
    float2 position,
    float2 size,
    float time,
    float amplitude,
    float2 touchPos,
    float touchElapsed,
    float touchStrength
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    float edgeFade = smoothstep(0.0, 0.08, uv.x)
        * smoothstep(1.0, 0.92, uv.x)
        * smoothstep(1.0, 0.92, uv.y);
    float mask = smoothstep(0.45, 0.92, uv.y) * edgeFade;
    float dx = sin(uv.y * 28.0 + time * 1.8) * amplitude * mask;
    float dy = cos(uv.x * 22.0 - time * 1.4) * (amplitude * 0.45) * mask;

    if (touchStrength > 0.001 && touchElapsed >= 0.0 && touchElapsed < 1.8) {
        float2 delta = position - touchPos;
        float dist = length(delta);
        float waveRadius = touchElapsed * 150.0;
        float ring = exp(-pow((dist - waveRadius) / 22.0, 2.0));
        float decay = exp(-touchElapsed * 2.2) * edgeFade;
        float2 dir = dist > 0.5 ? (delta / dist) : float2(0.0, 0.0);
        float push = sin((dist - waveRadius) * 0.18) * ring * decay * touchStrength;
        dx += dir.x * push;
        dy += dir.y * push;
    }

    return float2(position.x + dx, position.y + dy);
}

/// Living Sanctuary organic motion:
/// 1. Gentle canopy wind sway on foliage
/// 2. Continuous pond shimmer
/// 3. Directional downward flowing waterfall advection inside each stage's waterfall bounds
/// 4. Interactive concentric touch ripples & radial growth shockwave
[[ stitchable ]] float2 livingSanctuaryMotion(
    float2 position,
    float2 size,
    float time,
    float breezeStrength,
    float waterStrength,
    float2 touchPos,
    float touchElapsed,
    float touchStrength,
    float growthElapsed,
    float4 waterfallBox // (xMin, yMin, xMax, yMax) in normalized 0..1 UVs; xMax <= xMin disables
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;

    // Fade all displacements cleanly to zero near all 4 borders so rounded corners stay crisp.
    float edgeFade = smoothstep(0.0, 0.08, uv.x)
        * smoothstep(1.0, 0.92, uv.x)
        * smoothstep(0.0, 0.08, uv.y)
        * smoothstep(1.0, 0.92, uv.y);

    float dx = 0.0;
    float dy = 0.0;

    // 1. Gentle organic canopy & bamboo breeze (upper/mid center of island).
    float radialCenter = 1.0 - smoothstep(0.18, 0.52, length(uv - float2(0.5, 0.44)));
    float canopyMask = (1.0 - smoothstep(0.32, 0.68, uv.y)) * radialCenter * edgeFade;
    float gust = sin(time * 0.65) * 0.35 + 0.65;
    float swayX = (sin(uv.y * 13.0 + time * 1.45) * 0.65 + cos(uv.x * 9.5 - time * 1.05) * 0.35) * breezeStrength * gust;
    float swayY = sin(uv.x * 11.0 + time * 1.15) * (breezeStrength * 0.35) * gust;
    dx += swayX * canopyMask;
    dy += swayY * canopyMask;

    // 2. Continuous pond micro-shimmer (lower half).
    float waterMask = smoothstep(0.36, 0.86, uv.y) * edgeFade;
    dx += sin(uv.y * 26.0 + time * 1.9) * waterStrength * waterMask;
    dy += cos(uv.x * 20.0 - time * 1.5) * (waterStrength * 0.45) * waterMask;

    // 3. Directional downward waterfall advection on stages with falling streams.
    if (waterfallBox.z > waterfallBox.x && waterfallBox.w > waterfallBox.y) {
        float wfX = smoothstep(waterfallBox.x - 0.025, waterfallBox.x + 0.015, uv.x)
            * (1.0 - smoothstep(waterfallBox.z - 0.015, waterfallBox.z + 0.025, uv.x));
        float wfY = smoothstep(waterfallBox.y - 0.015, waterfallBox.y + 0.025, uv.y)
            * (1.0 - smoothstep(waterfallBox.w - 0.025, waterfallBox.w + 0.02, uv.y));
        float wfMask = wfX * wfY * edgeFade;
        if (wfMask > 0.001) {
            float rushA = sin(uv.y * 46.0 - time * 7.8 + uv.x * 18.0);
            float rushB = cos(uv.y * 31.0 - time * 5.4 - uv.x * 24.0);
            dy -= (1.5 + rushA * 1.65 + rushB * 0.85) * wfMask * (0.9 + waterStrength * 0.55);
            dx += sin(uv.y * 38.0 - time * 6.2) * 1.15 * wfMask;
        }
    }

    // 4. Interactive concentric water ripple on tap.
    if (touchStrength > 0.001 && touchElapsed >= 0.0 && touchElapsed < 1.8) {
        float2 delta = position - touchPos;
        float dist = length(delta);
        float waveRadius = touchElapsed * 155.0;
        float ring = exp(-pow((dist - waveRadius) / 20.0, 2.0));
        float decay = exp(-touchElapsed * 2.1) * edgeFade;
        float2 dir = dist > 0.5 ? (delta / dist) : float2(0.0, 0.0);
        float push = sin((dist - waveRadius) * 0.19) * ring * decay * touchStrength;
        dx += dir.x * push;
        dy += dir.y * push;
    }

    // 5. Growth evolution shockwave expanding gently from island center.
    if (growthElapsed >= 0.0 && growthElapsed < 1.6) {
        float2 center = safeSize * 0.5;
        float2 delta = position - center;
        float dist = length(delta);
        float maxR = length(safeSize) * 0.55;
        float waveR = growthElapsed * (maxR * 0.85);
        float ring = exp(-pow((dist - waveR) / 26.0, 2.0));
        float decay = exp(-growthElapsed * 1.9) * edgeFade;
        float2 dir = dist > 0.5 ? (delta / dist) : float2(0.0, 0.0);
        float bloomPush = sin((dist - waveR) * 0.14) * ring * decay * 5.2;
        dx += dir.x * bloomPush;
        dy += dir.y * bloomPush;
    }

    return float2(position.x + dx, position.y + dy);
}

/// Living Sanctuary dynamic lighting: drifting diagonal sunbeams in Day/Dawn,
/// warm breathing lantern & bioluminescent lotus shimmer at Night, plus roots-to-canopy growth radiance.
[[ stitchable ]] half4 sanctuaryLivingLight(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    float timeMode,     // 0 = daylight, 1 = morning golden dew, 2 = evening lanterns/night
    float growthElapsed // >= 0 && < 1.6 triggers upward emerald-gold growth radiance
) {
    if (currentColor.a <= half(0.01)) {
        return currentColor;
    }
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    half3 rgb = currentColor.rgb;

    if (timeMode > 1.5) {
        // Evening lanterns & bioluminescent lotus glow
        float breath = 0.5 + 0.5 * sin(time * 1.45);
        float lotusDist = length((uv - float2(0.58, 0.49)) * float2(1.0, 1.15));
        float lotusHalo = exp(-pow(lotusDist * 3.1, 2.0)) * (0.08 + 0.07 * breath);
        float lanternDist = length((uv - float2(0.39, 0.65)) * float2(1.1, 1.2));
        float lanternHalo = exp(-pow(lanternDist * 3.8, 2.0)) * (0.09 + 0.06 * sin(time * 2.1 + 1.2));

        rgb += half3(0.20, 0.78, 0.60) * half(lotusHalo) * currentColor.a;
        rgb += half3(1.00, 0.68, 0.24) * half(lanternHalo) * currentColor.a;
    } else {
        // Drifting soft volumetric sunbeams from upper-left
        float beamCoord = uv.x * 0.72 - uv.y * 0.48;
        float drift = sin(time * 0.42) * 0.12;
        float beamA = exp(-pow((beamCoord - (0.05 + drift)) * 5.2, 2.0));
        float beamB = exp(-pow((beamCoord - (0.34 - drift * 0.7)) * 6.5, 2.0));
        float topFade = 1.0 - smoothstep(0.15, 0.92, uv.y);
        float sunStrength = (beamA * 0.11 + beamB * 0.07) * topFade;

        half3 sunTint = (timeMode > 0.5)
            ? half3(1.00, 0.86, 0.62)  // Morning golden dew
            : half3(0.96, 1.00, 0.96); // Crisp botanical daylight
        rgb += sunTint * half(sunStrength) * currentColor.a;
    }

    // Roots-to-canopy Growth Awakening Radiance
    if (growthElapsed >= 0.0 && growthElapsed < 1.6) {
        float sweepY = 1.15 - (growthElapsed / 1.45) * 1.35;
        float band = exp(-pow((uv.y - sweepY) * 5.5, 2.0));
        float radial = 1.0 - smoothstep(0.08, 0.62, length(uv - float2(0.5, 0.5)));
        float fade = sin(clamp(growthElapsed / 1.6, 0.0, 1.0) * 3.14159);
        float radiance = band * radial * fade * 0.42;
        half3 growthTint = mix(half3(0.22, 0.85, 0.62), half3(1.0, 0.84, 0.42), half(clamp(1.0 - uv.y, 0.0, 1.0)));
        rgb += growthTint * half(radiance) * currentColor.a;
    }

    return half4(clamp(rgb, half3(0.0), half3(1.0)), currentColor.a);
}

/// Organic bottom-to-top root-to-canopy growth reveal used when evolving between Sanctuary stages.
[[ stitchable ]] half4 sanctuaryGrowthReveal(
    float2 position,
    half4 currentColor,
    float2 size,
    float time,
    float revealProgress // 0.0 = hidden, 1.0 = fully grown
) {
    if (revealProgress >= 0.999) {
        return currentColor;
    }
    if (revealProgress <= 0.001 || currentColor.a <= half(0.005)) {
        return half4(0.0);
    }

    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;

    // Wavy botanical growth frontier rising from y = 1.08 (roots) upward to y = -0.08 (crown).
    float frontier = 1.08 - revealProgress * 1.16;
    float wave = sin(uv.x * 15.0 + time * 3.4) * 0.028 + cos(uv.x * 23.0 - time * 2.2) * 0.014;
    float dist = (uv.y - (frontier + wave));

    // Pixels below the frontier (dist > 0) are grown; above fade cleanly.
    float mask = smoothstep(-0.075, 0.045, dist);
    float edgeGlow = exp(-pow(dist * 18.0, 2.0)) * sin(clamp(revealProgress, 0.0, 1.0) * 3.14159);

    half3 glowColor = mix(half3(0.24, 0.88, 0.64), half3(1.0, 0.86, 0.45), half(clamp(1.0 - uv.y, 0.0, 1.0)));
    half3 rgb = clamp(currentColor.rgb + glowColor * half(edgeGlow * 0.55), half3(0.0), half3(1.0));
    half alpha = currentColor.a * half(mask);
    return half4(rgb * half(mask), alpha);
}
