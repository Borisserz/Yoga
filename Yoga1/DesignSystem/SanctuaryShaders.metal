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

/// Gentle water-surface shimmer for floating 3D Sanctuary dioramas.
[[ stitchable ]] float2 waterRipple(
    float2 position,
    float2 size,
    float time,
    float amplitude
) {
    float2 uv = position / max(size, float2(1.0));
    // Restrict subtle shimmer to the lower water/mist portion of the diorama.
    float mask = smoothstep(0.45, 0.95, uv.y);
    float dx = sin(uv.y * 28.0 + time * 1.8) * amplitude * mask;
    float dy = cos(uv.x * 22.0 - time * 1.4) * (amplitude * 0.45) * mask;
    return float2(position.x + dx, position.y + dy);
}
