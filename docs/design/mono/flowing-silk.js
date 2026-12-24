// Moving brass: one WebGL context draws every visible card. Each look is a slow,
// continuous flow. Used only by flowing.html.
const FLOW_FRAG = `precision highp float;
uniform vec2 uSize, uHand; uniform float uTime, uLook, uPower, uSeed, uPull; uniform vec3 uGround, uDeep, uWarm;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void main() {
  vec2 at = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y), uv = at / uSize;
  float t = uTime, a = 0., tone = .5; vec2 p = at / 350.;           // same cloth on a banner and a tall card
  vec2 h = p - uHand; p += h * exp(-dot(h, h) * 14.) * uPull * .55; // the cloth gives under a finger
  float x = p.x, y = p.y; float right = mix(.45, 1., smoothstep(0., .8, uv.x));
  if (uLook < .5) { // as in the app today
    for (float i = 0.; i < 3.; i++) { float d = uv.y - .08 - i * .1 - .022 * sin(uv.x * (3. + i) + t * .12 * (1. + i * .3) + i * 2.); a += smoothstep(-.012, .03, d) * exp(-max(d, 0.) * 7.) * .5; tone += (i - 1.) * .13; }
    a *= right * (1. - smoothstep(.36, .56, uv.y)) * .8;
  } else if (uLook < 1.5) { // river: long folds running across
    float v = y * 3.1 - x * .9 + .55 * sin(x * 2.3 + t * .55) + .28 * sin(x * 4.3 - t * .42 + y * 2.4);
    float f = .5 + .5 * sin(v * 2.2 - t * .5), g = .5 + .5 * sin(v * 5.1 + x * 1.7 - t * .33);
    tone = .15 + .75 * f; a = (.1 + .8 * f * f * f + .14 * g * f) * right;
  } else if (uLook < 2.5) { // passing light: a wide sheen crosses, then rests
    float k = x * .82 - y * .58 + .07 * sin(y * 4. + t * .3), c = mod(t * .11, 2.6) - .75, d = k - c;
    float w = .5 + .5 * sin(k * 9. + .5 * sin(y * 3. + t * .2));
    a = exp(-d * d * 11.) * (.5 + .26 * w) + .12 * w * right + .06; tone = .45 + .5 * exp(-d * d * 20.);
  } else if (uLook < 3.5) { // molten: metal turning over itself
    vec2 q = p * 1.75; for (float i = 1.; i < 5.; i++) { q.x += .55 / i * sin(i * 1.6 * q.y + t * .34 + i * 1.3); q.y += .45 / i * cos(i * 1.4 * q.x + t * .27 + i * .7); }
    float f = pow(.5 + .5 * sin(q.x * 2.1 + q.y * 1.6), 2.2); tone = .2 + .5 * f + .3 * (.5 + .5 * sin(q.x * 1.3 - q.y)); a = (.08 + .85 * f) * right;
  } else if (uLook < 4.5) { // ribbon: one band that twists as it travels
    float m = .3 + .13 * sin(x * 3.1 - t * .45) + .05 * sin(x * 5.7 + t * .3), r = sin(x * 2.5 - t * .38 + .6), w = .03 + .15 * sqrt(r * r + .012);
    float d = (y - m + .16 * (x - .5)) / w, b = 1. - smoothstep(.86, 1.02, abs(d)); 
    tone = .5 + .42 * sin(d * 1.5 * r / (abs(r) + .3) + x * 2. - t * .2); a = b * (.38 + .46 * tone) + exp(-d * d * .35) * .07;
  } else if (uLook < 5.5) { // strands: fine threads drawn along
    for (float i = 0.; i < 12.; i++) { float k = i / 11. - .5, m = .3 + .1 * sin(x * 2.7 - t * .4) + k * (.13 + .2 * (.5 + .5 * sin(x * 2.2 + t * .26 + 1.))) + .012 * sin(x * 6. + t * .6 + i * .8);
      float d = y - m; a += exp(-d * d * 26000.) * (.45 + .4 * sin(x * 4. - t * .9 + i * 1.9)) + exp(-d * d * 1500.) * .055; }
    tone = .62 + .35 * sin(x * 3. - t * .4);
  } else if (uLook < 6.5) { // curtain: hanging folds that sway
    float s = x + .05 * (.4 + y) * sin(y * 2.6 + t * .5) + .03 * sin(t * .33 + x * 5.);
    float f = .5 + .5 * sin(s * 11. + .7 * sin(s * 4.3 + t * .3)), g = .5 + .5 * sin(s * 3.1 - t * .34);
    tone = .15 + .7 * f; a = (.06 + .7 * f * f * f) * (.35 + .65 * g) * mix(1., .55, smoothstep(0., .9, uv.y));
  } else { // smoke: soft light drifting up
    vec2 q = p * vec2(1.7, 2.1) + vec2(t * .07, t * .1); float n = noise(q + 1.6 * noise(q * .8 - t * .06)); n = n * .7 + .3 * noise(q * 2.3 + n * 2. + t * .05);
    a = smoothstep(.36, .82, n) * .8; tone = .25 + .7 * n;
  }
  vec3 c = mix(uGround, mix(uDeep, uWarm, clamp(tone, 0., 1.)), clamp(a, 0., 1.) * uPower);
  gl_FragColor = vec4(c + (hash(at + uSeed) - .5) * .012, 1.);
}`;
const flow = (() => {
  const gc = document.createElement('canvas'), gl = gc.getContext('webgl', { preserveDrawingBuffer: true }), U = {};
  const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let clock = 20, last = 0, rush = 0; const hand = { el: null, x: 0, y: 0, pull: 0 };
  const api = { look: 1, speed: 1, power: .5, ground: [0, 0, 0], deep: [0, 0, 0], warm: [1, 1, 1], still, paused: false, rush() { rush = 1; }, paint, at(t) { clock = t; } };
  if (gl) {
    const pr = gl.createProgram(), sh = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(s)); gl.attachShader(pr, s); };
    sh(gl.VERTEX_SHADER, 'attribute vec2 a; void main() { gl_Position = vec4(a, 0., 1.); }'); sh(gl.FRAGMENT_SHADER, FLOW_FRAG); gl.linkProgram(pr); gl.useProgram(pr);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    const a = gl.getAttribLocation(pr, 'a'); gl.enableVertexAttribArray(a); gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
    for (const n of ['uSize', 'uHand', 'uTime', 'uLook', 'uPower', 'uSeed', 'uPull', 'uGround', 'uDeep', 'uWarm']) U[n] = gl.getUniformLocation(pr, n);
  }
  function paint(all) {
    if (!gl) return;
    for (const c of document.querySelectorAll('canvas[data-flow]')) {
      const w = c.offsetWidth, h = c.offsetHeight, r = c.getBoundingClientRect(); if (!w || (!all && (r.bottom < 0 || r.top > innerHeight))) continue;
      const m = c.dataset.metal ? METALS[c.dataset.metal][document.documentElement.dataset.theme] : api;
      if (gc.width !== w || gc.height !== h) { gc.width = w; gc.height = h; } if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
      gl.viewport(0, 0, w, h); gl.uniform2f(U.uSize, w, h); const look = c.dataset.flow === '' ? api.look : +c.dataset.flow;
      gl.uniform1f(U.uLook, look); gl.uniform1f(U.uTime, (look ? clock : clock / Math.max(api.speed, .1)) + +(c.dataset.seed || 0) * 7.3);
      gl.uniform1f(U.uPower, (look ? api.power : .4) * (m.lift || 1)); gl.uniform1f(U.uSeed, 0);
      const mine = hand.el && hand.el.contains(c); gl.uniform1f(U.uPull, mine ? hand.pull : 0); gl.uniform2f(U.uHand, (hand.x - r.left) / 350, (hand.y - r.top) / 350);
      for (const [n, v] of [['uGround', m.ground], ['uDeep', m.deep], ['uWarm', m.warm]]) gl.uniform3f(U[n], ...v.map(k => k / 255));
      gl.drawArrays(gl.TRIANGLES, 0, 3); c.getContext('2d').drawImage(gc, 0, 0);
    }
  }
  (function loop(n) { requestAnimationFrame(loop); if (still || api.paused || n - last < 32) return; const dt = Math.min(.1, (n - last) / 1000); last = n; clock += dt * api.speed * (1 + rush * 7); rush = Math.max(0, rush - dt * 1.5); hand.pull += ((hand.el ? 1 : 0) - hand.pull) * .08; paint(); })(0);
  addEventListener('pointermove', e => { const el = e.target.closest && e.target.closest('.card'); if (el !== hand.el) hand.pull = 0; hand.el = el; hand.x = e.clientX; hand.y = e.clientY; }, { passive: true });
  return api;
})();
