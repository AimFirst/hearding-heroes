#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uProgress;
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
    vec2 uv = FlutterFragCoord().xy / uResolution;
    vec4 texColor = texture(uTexture, uv);
    if (texColor.a == 0.0) {
        fragColor = vec4(0.0);
    } else {
        vec3 iceTint = vec3(0.2, 0.75, 1.0);
        vec3 tinted = mix(texColor.rgb, iceTint, 0.55 * uProgress);
        tinted += vec3(0.1, 0.2, 0.3) * (1.0 - uv.y) * uProgress;
        fragColor = vec4(tinted, texColor.a);
    }
}
