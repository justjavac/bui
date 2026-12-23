// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const WALL : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "float vnoise(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);\n" +
  "}\n" +
  "float fbm(vec2 p) { return 0.5 * vnoise(p) + 0.25 * vnoise(p * 2.03 + 1.7) + 0.125 * vnoise(p * 4.1 + 9.2) + 0.0625 * vnoise(p * 8.3 + 3.1); }\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float g = U[1];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    // a click tears the wall: horizontal slices jump sideways for a quarter second, easing out\n" +
  "    if (g >= 0.0 && g < 0.28) {\n" +
  "        float k = 1.0 - g / 0.28;\n" +
  "        float band = floor(uv.y * 28.0);\n" +
  "        float r = hash(vec2(band, floor(t * 40.0)));\n" +
  "        uv.x += step(0.55, r) * (r - 0.55) * 0.5 * k * k;\n" +
  "    }\n" +
  "    // poster panels: ragged columns, some white, some blue, black seams\n" +
  "    float cx = uv.x * 6.0 + 0.35 * vnoise(vec2(uv.y * 2.0, 3.0));\n" +
  "    float col = floor(cx);\n" +
  "    float blueCol = step(0.5, hash(vec2(col, 7.0)));\n" +
  "    float seam = step(0.465, abs(fract(cx) - 0.5));\n" +
  "    float bar = step(0.985, fract(uv.y * 3.0 + hash(vec2(col, 1.0))));\n" +
  "    // ink: a slow, domain-warped flow, with a glossy streak inside it\n" +
  "    vec2 q = uv * vec2(box_size.x / box_size.y, 1.0) * 2.2;\n" +
  "    float w = fbm(q * 1.3 + vec2(t * 0.04, -t * 0.03));\n" +
  "    float n = fbm(q + 1.6 * w + vec2(0.0, t * 0.05) + col * 0.37);\n" +
  "    float ink = smoothstep(0.5, 0.53, n);\n" +
  "    float gloss = smoothstep(0.6, 0.63, n) * (1.0 - smoothstep(0.64, 0.7, n));\n" +
  "    vec3 white = vec3(0.95, 0.95, 0.97); vec3 blue = vec3(0.06, 0.06, 0.95); vec3 deep = vec3(0.01, 0.01, 0.3);\n" +
  "    vec3 c = blueCol < 0.5 ? mix(white, blue, ink) : mix(blue, deep, ink);\n" +
  "    c = mix(c, vec3(0.6, 0.65, 1.0), gloss * 0.85);\n" +
  "    c *= 1.0 - 0.95 * max(seam, bar);\n" +
  "    // xerox print: halftone in the blue, scanlines, grain, crushed contrast\n" +
  "    vec2 cell = fract(p / 5.0) - 0.5;\n" +
  "    c *= 1.0 - 0.18 * blueCol * step(length(cell), 0.25);\n" +
  "    c *= 0.92 + 0.08 * sin(p.y * 1.5708);\n" +
  "    c += (hash(p + fract(t * 7.0) * 50.0) - 0.5) * 0.09;\n" +
  "    c = clamp((c - 0.06) * 1.15, 0.0, 1.0);\n" +
  "    // the first frames of a click flash inverted\n" +
  "    if (g >= 0.0 && g < 0.05) c = vec3(1.0) - c;\n" +
  "    return vec4(c, 1.0);\n" +
  "}\n" +
  ""
