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
    // Fade shimmer cleanly to zero at all edges so rounded corners never warp.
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
