// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const SCENE : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "float vnoise(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);\n" +
  "}\n" +
  "// a five-point jagged star's radius factor at angle a (a triangle wave around the circle)\n" +
  "float jag(float a, float n, float depth) { return 1.0 + depth * abs(fract(a * n / 6.2831853) - 0.5) * 2.0; }\n" +
  "// distance to the segment a-b\n" +
  "float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a; vec2 ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float pulse = U[1];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    float asp = box_size.x / box_size.y;\n" +
  "    vec2 q = vec2(uv.x * asp, uv.y);\n" +
  "    // the red room: a deep red wall, window frames, grime\n" +
  "    vec3 col = mix(vec3(0.45, 0.0, 0.03), vec3(0.86, 0.04, 0.09), 0.55 * smoothstep(0.0, 0.7, uv.x) + 0.45 * vnoise(q * 2.5 + t * 0.04));\n" +
  "    float fx = abs(fract(q.x * 1.3 + 0.15 * uv.y) - 0.5);\n" +
  "    float fy = abs(fract(uv.y * 2.2 + 0.1) - 0.5);\n" +
  "    col *= 1.0 - 0.5 * max(smoothstep(0.43, 0.46, fx), smoothstep(0.44, 0.47, fy) * step(fx, 0.43));\n" +
  "    col *= 0.78 + 0.22 * vnoise(q * 24.0);\n" +
  "    // the starburst: black and white jagged rings turning outward, on the right\n" +
  "    vec2 d = q - vec2(asp * 0.86, 0.6);\n" +
  "    float r = length(d); float a = atan2(d.y, d.x) + t * 0.05;\n" +
  "    float rings = fract(r * 15.0 / jag(a, 5.0, 0.6) - t * 0.25);\n" +
  "    vec3 burst = vec3(step(0.5, rings) * 0.88 + 0.05);\n" +
  "    float edge = q.x - asp * 0.6 - 0.06 * sin(uv.y * 11.0) - 0.04 * (fract(uv.y * 5.0) - 0.5);\n" +
  "    col = mix(col, burst, smoothstep(-0.002, 0.002, edge));\n" +
  "    // the white star behind the menu, inked\n" +
  "    vec2 s = q - vec2(asp * 0.44, 0.47);\n" +
  "    float sr = length(s) / (0.3 * jag(atan2(s.y, s.x) + 0.3, 5.0, 0.75));\n" +
  "    col = mix(col, vec3(0.02), smoothstep(1.02, 1.0, sr));\n" +
  "    col = mix(col, vec3(0.93), smoothstep(0.985, 0.965, sr));\n" +
  "    // a black blot over the middle, ragged\n" +
  "    vec2 b = (q - vec2(asp * 0.64, 0.66)) / vec2(0.3, 0.42);\n" +
  "    float blot = length(b) + 0.12 * vnoise(q * 9.0) - 0.06;\n" +
  "    col = mix(col, vec3(0.02), smoothstep(1.0, 0.98, blot));\n" +
  "    // halftone, white on the black, top of the blot\n" +
  "    vec2 cell = fract(q * 46.0) - 0.5;\n" +
  "    float tone = smoothstep(0.38, 0.05, length(q - vec2(asp * 0.66, 0.32)));\n" +
  "    col = mix(col, vec3(0.9), step(length(cell), 0.28 * tone) * step(blot, 1.0));\n" +
  "    // the red brush slash\n" +
  "    float stroke = min(seg(q, vec2(asp * 0.56, 0.14), vec2(asp * 0.52, 0.52)), seg(q, vec2(asp * 0.52, 0.52), vec2(asp * 0.7, 0.6)));\n" +
  "    float w = 0.045 + 0.012 * vnoise(q * 30.0);\n" +
  "    col = mix(col, vec3(0.02), smoothstep(w + 0.008, w + 0.004, stroke));\n" +
  "    col = mix(col, vec3(0.78, 0.02, 0.04), smoothstep(w, w - 0.004, stroke));\n" +
  "    // a confirm: the scene flashes\n" +
  "    if (pulse >= 0.0) col = mix(col, vec3(1.0), 0.5 * exp(-pulse * 10.0));\n" +
  "    return vec4(col, 1.0);\n" +
  "}\n" +
  ""
