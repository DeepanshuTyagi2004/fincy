#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Port of the silk in docs/design/mono/studio/kit.js. No arrays: the eight
// spending heights come as two vec4s, which every backend can read.
uniform vec2 uSize;
uniform float uTime;
uniform float uDark;  // 1 when the ground is dark
uniform float uCover; // 1 to cover all, 0 to fade into the ground
uniform float uFlow;  // 0 plain, 1 ribbon, 2 drape, 3 veils, 4 strands
uniform vec4 uLow;    // heights 0 to 3
uniform vec4 uHigh;   // heights 4 to 7
uniform vec3 uDeep;
uniform vec3 uWarm;
uniform vec3 uGround;

out vec4 fragColor;

float grain(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float near(float x, float i) {
  float d = x - i;
  return exp(-d * d * 1.1);
}

// The spending curve, drifting a little.
float shape(float x) {
  x = clamp(x + .012 * sin(uTime * .3 + x * 6.), 0., 1.) * 7.;
  vec4 a = vec4(near(x, 0.), near(x, 1.), near(x, 2.), near(x, 3.));
  vec4 b = vec4(near(x, 4.), near(x, 5.), near(x, 6.), near(x, 7.));
  return (dot(a, uLow) + dot(b, uHigh)) /
      (dot(a, vec4(1.)) + dot(b, vec4(1.)));
}

// Four ways for cloth to follow that curve. Very quiet: a tint in the card,
// gone before the words. y runs up from the bottom.
vec3 flowing(vec2 uv) {
  float x = uv.x, y = uv.y, c = shape(x) - .5, s = uTime * .6;
  float a = 0., tone = .5;
  if (uFlow < 1.5) { // ribbon
    float d = (y - .75 - .15 * c - .02 * sin(x * 4. + s * .5)) /
        (.15 + .04 * sin(x * 3. - s * .3 + 1.));
    tone = .5 + .45 * sin(d * 1.6 + x * 4.5 - s * .4 + c * 2.);
    a = (1. - smoothstep(.1, 1.1, abs(d))) *
        (.8 + .2 * sin(d * 2.4 - x * 3. + s * .3));
  } else if (uFlow < 2.5) { // drape
    float f = .5 + .5 * sin(x * 13. +
        .8 * sin(y * 2.6 + s * .35 + x * 2.) + c * 2.);
    float g = .5 + .5 * sin(x * 5. - s * .25);
    tone = .2 + .4 * f + .3 * g;
    a = smoothstep(.5 - .2 * c, 1.02 - .2 * c, y) * (.62 + .38 * f);
  } else if (uFlow < 3.5) { // veils
    for (float i = 0.; i < 3.; i++) {
      float d = .92 - i * .1 + (.2 - i * .05) * c +
          .022 * sin(x * (3. + i) + s * (.3 + i * .1) + i * 2.) - y;
      float body = smoothstep(-.012, .03, d) * exp(-max(d, 0.) * 7.);
      a += body * .5;
      tone += body * (i - 1.) * .4;
    }
  } else { // strands
    for (float i = 0.; i < 9.; i++) {
      float k = i / 8. - .5;
      float d = y - .76 - .16 * c -
          k * mix(.12, .27, .5 + .5 * sin(x * 2.6 + s * .22 + 1.2)) -
          .01 * sin(x * 6. + s * .5 + i * .7);
      a += exp(-d * d * 9000.) * (.5 + .2 * sin(i * 1.7 + x * 3. - s * .4)) +
          exp(-d * d * 700.) * .1;
    }
    tone = .5 + .4 * sin(x * 3. + y * 5. + s * .2);
  }
  // As strong as words over it allow: less on the lighter brass of paper.
  a = clamp(a, 0., 1.) * mix(.35, 1., smoothstep(0., .7, x)) *
      smoothstep(.44, .64, y) * mix(.4, .31, smoothstep(.18, .3, uGround.r));
  return mix(uGround, mix(uDeep, uWarm, clamp(tone, 0., 1.)), a);
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  vec2 uv = vec2(at.x / uSize.x, 1. - at.y / uSize.y);
  if (uFlow > .5) {
    fragColor = vec4(flowing(uv) + (grain(at) - .5) * .014, 1.);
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
