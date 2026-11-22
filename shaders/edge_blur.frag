#version 460 core
#include <flutter/runtime_effect.glsl>

// Single-pass progressive 2D Gaussian blur using a jittered Vogel disk.
// Using a single shader pass avoids ImageFilter.compose issues and guarantees
// isotropic X/Y blur without directional stretching.

uniform vec2 u_size;      // engine: input texture size
uniform vec4 u_band;      // band in texture pixels: x, y, width, height
uniform float u_sigma;    // sigma at the edge, texture pixels
uniform float u_edge;     // 0 top, 1 bottom, 2 left, 3 right
uniform vec4 u_curve0;    // falloff curve sampled at t = 0/7 .. 3/7
uniform vec4 u_curve1;    // falloff curve sampled at t = 4/7 .. 7/7
uniform vec4 u_tint;      // premultiplied tint

uniform sampler2D u_texture;

out vec4 frag_color;

const int SAMPLES = 36;
const float GOLDEN_ANGLE = 2.39996323;
const float TWO_PI = 6.28318530718;

float strength(float t) {
  float x = clamp(t, 0.0, 1.0) * 7.0;
  vec4 lo = max(vec4(0.0), 1.0 - abs(vec4(x) - vec4(0.0, 1.0, 2.0, 3.0)));
  vec4 hi = max(vec4(0.0), 1.0 - abs(vec4(x) - vec4(4.0, 5.0, 6.0, 7.0)));
  return clamp(dot(u_curve0, lo) + dot(u_curve1, hi), 0.0, 1.0);
}

// 1 at the blurred edge, 0 at the far side of the band
float progress(vec2 p) {
  vec2 local = (p - u_band.xy) / u_band.zw;
  if (u_edge < 0.5) return 1.0 - local.y;
  if (u_edge < 1.5) return local.y;
  if (u_edge < 2.5) return 1.0 - local.x;
  return local.x;
}

float interleavedGradientNoise(vec2 p) {
  return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 uv = p / u_size;

  float s = strength(progress(p));
  float sigma = u_sigma * s;

  vec4 color = texture(u_texture, uv);
  if (sigma >= 0.35) {
    float max_r = 2.5 * sigma;
    float k = -0.5 / (sigma * sigma);
    float rot = TWO_PI * interleavedGradientNoise(p);
    vec2 inv_size = 1.0 / u_size;

    // Skip out-of-bounds samples instead of clamping to the border texel.
    vec2 uv_min = vec2(0.5) * inv_size;
    vec2 uv_max = vec2(1.0) - uv_min;

    vec4 sum = color;
    float weights = 1.0;
    for (int i = 0; i < SAMPLES; i++) {
      float t_r = sqrt((float(i) + 0.5) / float(SAMPLES));
      float r = t_r * max_r;
      float angle = float(i) * GOLDEN_ANGLE + rot;
      vec2 offset = vec2(cos(angle), sin(angle)) * r * inv_size;
      vec2 s_uv = uv + offset;

      if (s_uv.x >= uv_min.x && s_uv.x <= uv_max.x && s_uv.y >= uv_min.y && s_uv.y <= uv_max.y) {
        float w = exp(r * r * k);
        sum += texture(u_texture, s_uv) * w;
        weights += w;
      }
    }
    color = sum / weights;
  }

  color = color * (1.0 - u_tint.a * s) + u_tint * s;
  frag_color = color;
}
