#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The still-room silk is a port of docs/design/mono/studio/kit.js, the seven
// flows of docs/design/mono/flowing-silk.js.
uniform vec2 uSize;
uniform float uTime;
uniform float uDark;  // 1 when the ground is dark
uniform float uCover; // 1 to cover all, 0 to fade into the ground
uniform float uFlow;  // 0 plain, else 1 to 7: the order of SilkFlow
uniform float uPower; // the most silk a flow lays over the ground
uniform vec3 uDeep;
uniform vec3 uWarm;
uniform vec3 uGround;

out vec4 fragColor;

float grain(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3. - 2. * f);
  return mix(mix(grain(i), grain(i + vec2(1., 0.)), f.x),
      mix(grain(i + vec2(0., 1.)), grain(i + vec2(1., 1.)), f.x), f.y);
}

// Seven slow flows. The cloth has one scale on a banner and on a tall card;
// y runs down.
vec3 flowing(vec2 at) {
  float t = uTime, a = 0., tone = .5;
  vec2 uv = at / uSize, p = at / 350.;
  float x = p.x, y = p.y, right = mix(.45, 1., smoothstep(0., .8, uv.x));
  if (uFlow < 1.5) { // river: long folds running across
    float v = y * 3.1 - x * .9 + .55 * sin(x * 2.3 + t * .55) + .28 * sin(x * 4.3 - t * .42 + y * 2.4);
    float f = .5 + .5 * sin(v * 2.2 - t * .5), g = .5 + .5 * sin(v * 5.1 + x * 1.7 - t * .33);
    tone = .15 + .75 * f; a = (.1 + .8 * f * f * f + .14 * g * f) * right;
  } else if (uFlow < 2.5) { // passing light: a wide sheen crosses, then rests
    float k = x * .82 - y * .58 + .07 * sin(y * 4. + t * .3), c = mod(t * .11, 2.6) - .75, d = k - c;
    float w = .5 + .5 * sin(k * 9. + .5 * sin(y * 3. + t * .2));
    a = exp(-d * d * 11.) * (.5 + .26 * w) + .12 * w * right + .06; tone = .45 + .5 * exp(-d * d * 20.);
  } else if (uFlow < 3.5) { // molten: metal turning over itself
    vec2 q = p * 1.75; for (float i = 1.; i < 5.; i++) { q.x += .55 / i * sin(i * 1.6 * q.y + t * .34 + i * 1.3); q.y += .45 / i * cos(i * 1.4 * q.x + t * .27 + i * .7); }
    float f = pow(.5 + .5 * sin(q.x * 2.1 + q.y * 1.6), 2.2); tone = .2 + .5 * f + .3 * (.5 + .5 * sin(q.x * 1.3 - q.y)); a = (.08 + .85 * f) * right;
  } else if (uFlow < 4.5) { // ribbon: one band that twists as it travels
    float m = .3 + .13 * sin(x * 3.1 - t * .45) + .05 * sin(x * 5.7 + t * .3), r = sin(x * 2.5 - t * .38 + .6), w = .03 + .15 * sqrt(r * r + .012);
    float d = (y - m + .16 * (x - .5)) / w, b = 1. - smoothstep(.86, 1.02, abs(d));
    tone = .5 + .42 * sin(d * 1.5 * r / (abs(r) + .3) + x * 2. - t * .2); a = b * (.38 + .46 * tone) + exp(-d * d * .35) * .07;
  } else if (uFlow < 5.5) { // strands: fine threads drawn along
    for (float i = 0.; i < 12.; i++) { float k = i / 11. - .5, m = .3 + .1 * sin(x * 2.7 - t * .4) + k * (.13 + .2 * (.5 + .5 * sin(x * 2.2 + t * .26 + 1.))) + .012 * sin(x * 6. + t * .6 + i * .8);
      float d = y - m; a += exp(-d * d * 26000.) * (.45 + .4 * sin(x * 4. - t * .9 + i * 1.9)) + exp(-d * d * 1500.) * .055; }
    tone = .62 + .35 * sin(x * 3. - t * .4);
  } else if (uFlow < 6.5) { // curtain: hanging folds that sway
    float s = x + .05 * (.4 + y) * sin(y * 2.6 + t * .5) + .03 * sin(t * .33 + x * 5.);
    float f = .5 + .5 * sin(s * 11. + .7 * sin(s * 4.3 + t * .3)), g = .5 + .5 * sin(s * 3.1 - t * .34);
    tone = .15 + .7 * f; a = (.06 + .7 * f * f * f) * (.35 + .65 * g) * mix(1., .55, smoothstep(0., .9, uv.y));
  } else { // smoke: soft light drifting up
    vec2 q = p * vec2(1.7, 2.1) + vec2(t * .07, t * .1); float n = noise(q + 1.6 * noise(q * .8 - t * .06)); n = n * .7 + .3 * noise(q * 2.3 + n * 2. + t * .05);
    a = smoothstep(.36, .82, n) * .8; tone = .25 + .7 * n;
  }
  return mix(uGround, mix(uDeep, uWarm, clamp(tone, 0., 1.)),
      clamp(a, 0., 1.) * uPower);
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  vec2 uv = vec2(at.x / uSize.x, 1. - at.y / uSize.y);
  if (uFlow > .5) {
    fragColor = vec4(flowing(at) + (grain(at) - .5) * .012, 1.);
    return;
  }
  vec2 p = uv * vec2(uSize.x / uSize.y, 1.) * mix(1.9, 1.3, uCover);
  for (float i = 1.; i < 5.; i++) {
    p.x += .55 / i * sin(i * 1.7 * p.y + uTime * .32 + i * 1.3);
    p.y += .45 / i * cos(i * 1.4 * p.x + uTime * .24 + i * .7);
  }
  float fold = pow(.5 + .5 * sin(p.x * 2.1 + p.y * 1.6), 1.7);
  float turn = .5 + .5 * sin(p.x * 1.3 - p.y * 1.1 + 1.);
  float place = smoothstep(.5, .92, uv.y + uv.x * .22 - .06) *
      mix(smoothstep(-.25, .6, uv.x), smoothstep(.1, .85, uv.x), uDark);
  vec3 cloth = mix(uDeep, uWarm, turn) + pow(fold, 5.) * vec3(.2, .15, .16);
  vec3 v = mix(
      mix(uGround, cloth, clamp(place * (.55 + fold * .9), 0., 1.)),
      mix(uDeep, uWarm, clamp(turn * .75 + fold * .5, 0., 1.)) +
          pow(fold, 5.) * .16,
      uCover);
  fragColor = vec4(v + (grain(at) - .5) * .03, 1.);
}
