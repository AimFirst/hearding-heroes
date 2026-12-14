#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uTime;

out vec4 fragColor;

void main() {
    vec2 uv = (FlutterFragCoord().xy - 0.5 * uResolution) / min(uResolution.x, uResolution.y);
    float dist = length(uv);
    float ring = smoothstep(0.42, 0.40, dist) * smoothstep(0.35, 0.37, dist);
    float angle = atan(uv.y, uv.x);
    float pulse = 0.5 + 0.5 * sin(angle * 6.0 + uTime * 4.0);
    vec3 cyanColor = vec3(0.0, 0.85, 1.0) * ring * (0.7 + 0.3 * pulse);
    fragColor = vec4(cyanColor, ring * 0.75);
}
