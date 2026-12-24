// The silk: slow folds of light, kept for the one card that asks something.
function silk(canvas) {
  const gl = canvas.getContext('webgl', { antialias: false });
  if (!gl) return { tint() {}, dye() {} };
  const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const shader = (type, source) => { const s = gl.createShader(type); gl.shaderSource(s, source); gl.compileShader(s); gl.attachShader(program, s); };
  const program = gl.createProgram();
  shader(gl.VERTEX_SHADER, 'attribute vec2 p; void main(){ gl_Position = vec4(p, 0., 1.); }');
  shader(gl.FRAGMENT_SHADER, `precision highp float;
    uniform vec2 size; uniform float t, black; uniform vec3 deep, warm;
    float grain(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
    void main(){
      vec2 uv = gl_FragCoord.xy / size, p = uv * vec2(size.x / size.y, 1.) * 1.9;
      for (float i = 1.; i < 5.; i++) {
        p.x += .55 / i * sin(i * 1.7 * p.y + t * .32 + i * 1.3);
        p.y += .45 / i * cos(i * 1.4 * p.x + t * .24 + i * .7);
      }
      float fold = .5 + .5 * sin(p.x * 2.1 + p.y * 1.6);
      fold = pow(fold, 1.7);
      // Folds stay along the top, so the words below always sit on a plain ground.
      float where = smoothstep(.5, .92, uv.y + uv.x * .22 - .06) * (black > .5 ? smoothstep(.1, .85, uv.x) : smoothstep(-.25, .6, uv.x));
      float turn = .5 + .5 * sin(p.x * 1.3 - p.y * 1.1 + 1.);
      vec3 ground = vec3(black > .5 ? .04 : .957);
      vec3 cloth = mix(deep, warm, turn) + pow(fold, 5.) * vec3(.2, .15, .16);
      vec3 v = mix(ground, cloth, clamp(where * (.55 + fold * .9), 0., 1.));
      gl_FragColor = vec4(v + (grain(gl_FragCoord.xy) - .5) * .03, 1.);
    }`);
  gl.linkProgram(program); gl.useProgram(program);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.bindAttribLocation(program, 0, 'p');
  gl.vertexAttribPointer(gl.getAttribLocation(program, 'p'), 2, gl.FLOAT, false, 0, 0);
  const at = name => gl.getUniformLocation(program, name);
  const size = at('size'), time = at('t'), black = at('black'), deep = at('deep'), warm = at('warm');
  const rgb = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255);
  let now = [0, 0, 0, 0, 0, 0], next = null;
  let isBlack = 0, seen = true;
  function draw(ms) {
    const w = Math.round(canvas.clientWidth * 1.5), h = Math.round(canvas.clientHeight * 1.5);
    if (w && (canvas.width !== w || canvas.height !== h)) { canvas.width = w; canvas.height = h; gl.viewport(0, 0, w, h); }
    gl.uniform2f(size, canvas.width, canvas.height); gl.uniform1f(time, 14 + ms / 1000); gl.uniform1f(black, isBlack);
    if (next) now = now.map((v, i) => v + (next[i] - v) * (still ? 1 : .08));
    gl.uniform3f(deep, ...now.slice(0, 3)); gl.uniform3f(warm, ...now.slice(3));
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; }).observe(canvas);
  const loop = ms => { if (seen) draw(ms); requestAnimationFrame(loop); };
  still ? draw(0) : requestAnimationFrame(loop);
  return { tint(value) { isBlack = value ? 1 : 0; draw(performance.now()); },
    dye([a, b]) { const first = !next; next = [...rgb(a), ...rgb(b)]; if (first) now = next; if (still) draw(0); } };
}
