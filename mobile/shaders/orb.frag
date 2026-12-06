// Living glass orb interior. Port of the prototype shader (docs/design/
// fincy-theme/prototype.html, Orbs FS): a two-tone flowing fbm body. The glass
// skin (highlight, rim, coloured shadow) is painted in Dart on top.
#include <flutter/runtime_effect.glsl>

uniform vec2 res;
uniform float t;
uniform float energy;
uniform float petals;
uniform float seed;
uniform vec3 c1;
uniform vec3 c2;
uniform vec3 c3;

out vec4 fragColor;

float h(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.3) * 43758.5453);
}

float n(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3. - 2. * f);
  return mix(
      mix(h(i), h(i + vec2(1., 0.)), f.x),
      mix(h(i + vec2(0., 1.)), h(i + vec2(1., 1.)), f.x),
      f.y);
}

float fbm(vec2 p) {
  float v = 0.;
  float a = .5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 5; i++) {
    v += a * n(p);
    p = m * p;
    a *= .5;
  }
  return v;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  // Flutter's y runs down, the prototype's runs up.
  frag.y = res.y - frag.y;
  vec2 uv = (frag * 2. - res) / res.y;
  float r = length(uv);
  float a = atan(uv.y, uv.x);
  float px = 2. / res.y;
  float alpha = smoothstep(1., 1. - px * 1.5, r);
  float z = sqrt(max(0., 1. - r * r));
  vec2 sp = uv / (0.55 + 0.45 * z);
  float tt = t;
  vec2 q = vec2(
      fbm(sp * .85 + vec2(0., tt * .25)),
      fbm(sp * .85 + vec2(5.2, 1.3) - tt * .2));
  float f = fbm(sp * .8 + 1.5 * q + vec2(tt * .12, -tt * .08));
  float g = fbm(sp * .95 - 1.4 * q.yx + vec2(-tt * .1, tt * .14) + 7.);
  float edge = smoothstep(.05, .55, r);
  float w1 = smoothstep(.42, .72,
      f + .22 * cos(petals * a - tt * .9 + r * 3.) * energy * edge);
  float w2 = smoothstep(.44, .74,
      g + .22 * cos((petals - 1.) * a + tt * .7 - r * 2.4) * energy * edge);
  vec3 col = mix(c3 * .85, c2 * .75, .5 + .5 * uv.y);
  col = mix(col, c1, w1);
  col = col + c2 * w2 * (1. - .55 * w1);
  col *= .6 + .4 * z;
  vec3 nrm = vec3(uv, z);
  float rim = pow(1. - z, 2.6);
  col += mix(c1, c2, .5 + .5 * sin(a + tt * .3)) * rim * .55 * energy;
  col += vec3(1.) * pow(max(dot(nrm, normalize(vec3(-.45, .55, .7))), 0.), 48.) * .55;
  col += c1 * .22 * exp(-r * r * 7.) * energy;
  fragColor = vec4(col * alpha, alpha);
}
