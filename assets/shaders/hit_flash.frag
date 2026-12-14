#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uIntensity;
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
    vec2 uv = FlutterFragCoord().xy / uResolution;
    vec4 texColor = texture(uTexture, uv);
    if (texColor.a == 0.0) {
        fragColor = vec4(0.0);
    } else {
        vec3 flashed = mix(texColor.rgb, vec3(1.0), clamp(uIntensity, 0.0, 1.0));
        fragColor = vec4(flashed, texColor.a);
    }
}
