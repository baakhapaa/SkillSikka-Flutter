#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_round;
uniform sampler2D u_texture;

out vec4 frag_color;

vec3 tap(vec2 uv) {
  return texture(u_texture, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

// Frost the backdrop in place. Samples stay on the same part of the video,
// so the picture keeps its size. A second image filter in front of this one
// was handing the shader a clear texture, which painted the discs solid white.
vec3 frost(vec2 uv) {
  vec2 px = 8.0 / u_size;
  vec3 color = tap(uv) * 0.16;
  color += tap(uv + px * vec2(1.0, 0.0)) * 0.10;
  color += tap(uv + px * vec2(-1.0, 0.0)) * 0.10;
  color += tap(uv + px * vec2(0.0, 1.0)) * 0.10;
  color += tap(uv + px * vec2(0.0, -1.0)) * 0.10;
  color += tap(uv + px * vec2(0.7, 0.7)) * 0.08;
  color += tap(uv + px * vec2(-0.7, 0.7)) * 0.08;
  color += tap(uv + px * vec2(0.7, -0.7)) * 0.08;
  color += tap(uv + px * vec2(-0.7, -0.7)) * 0.08;
  color += tap(uv + px * vec2(1.6, 0.3)) * 0.03;
  color += tap(uv + px * vec2(-1.6, 0.3)) * 0.03;
  color += tap(uv + px * vec2(0.3, 1.6)) * 0.03;
  color += tap(uv + px * vec2(-0.3, -1.6)) * 0.03;
  return color;
}

void main() {
  vec2 uv = FlutterFragCoord().xy / u_size;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif

  vec3 color = frost(uv);
  float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
  float vibrance = mix(1.0, 1.25, clamp(u_round, 0.0, 1.0));
  color = clamp(mix(vec3(luma), color, vibrance), 0.0, 1.0);

  frag_color = vec4(color, 1.0);
}
