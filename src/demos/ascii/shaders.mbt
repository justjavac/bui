// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const FIELD : String =   "\n" +
  "float hash21(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }\n" +
  "float noise(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p);\n" +
  "    float a = hash21(i); float b = hash21(i + vec2(1.0, 0.0));\n" +
  "    float c = hash21(i + vec2(0.0, 1.0)); float d = hash21(i + vec2(1.0, 1.0));\n" +
  "    vec2 u = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;\n" +
  "}\n" +
  "float fbm(vec2 p) {\n" +
  "    float v = 0.0; float a = 0.5;\n" +
  "    for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.05; a *= 0.5; }\n" +
  "    return v;\n" +
  "}\n" +
  "vec3 palette(float t) {\n" +
  "    vec3 base = vec3(0.008, 0.016, 0.011);\n" +
  "    vec3 mid = vec3(0.028, 0.082, 0.05);\n" +
  "    vec3 peak = vec3(0.05, 0.14, 0.085);\n" +
  "    float s = clamp(t, 0.0, 1.0);\n" +
  "    return mix(base, mix(mid, peak, smoothstep(0.52, 1.0, s)), smoothstep(0.0, 0.68, s));\n" +
  "}\n" +
  "// the scene at uv (0..1), pix (cell centre, logical px) for the grain\n" +
  "vec3 scene(vec2 uv, vec2 pix, float t) {\n" +
  "    vec2 ar = vec2(box_size.x / box_size.y, 1.0);\n" +
  "    vec2 p = (uv - 0.5) * ar;\n" +
  "    float l1 = fbm(p * 1.7 + vec2(t * 0.032, t * 0.012));\n" +
  "    float l2 = fbm(p * 2.3 + vec2(-t * 0.018, t * 0.024) + vec2(3.7, 1.4));\n" +
  "    float warp = fbm(p * 1.4 + vec2(l1 * 1.8, l2 * 1.4) + t * 0.015);\n" +
  "    float mixed = l1 * 0.42 + l2 * 0.32 + warp * 0.26;\n" +
  "    mixed *= 1.0 - smoothstep(0.42, 0.92, length(p));\n" +
  "    mixed = clamp(mixed + (hash21(pix + vec2(t * 47.0)) - 0.5) * 0.022, 0.0, 1.0);\n" +
  "    return palette(mixed);\n" +
  "}\n" +
  "// bit a of the 25-bit glyph n (exact in a float: n < 2^25 and even past 2^24)\n" +
  "float bit(float n, float a) { return mod(floor(n / exp2(a)), 2.0); }\n" +
  "float character(float n, vec2 p) {\n" +
  "    p = floor(p * vec2(4.0, 4.0) + 2.5);\n" +
  "    if (p.x < 0.0 || p.x > 4.0 || p.y < 0.0 || p.y > 4.0) return 0.0;\n" +
  "    return bit(n, p.x + 5.0 * p.y);\n" +
  "}\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float s = box_size.x / max(U[4], 1.0);\n" +
  "    float cell = 13.0 * s;\n" +
  "    vec2 uv = p / box_size;\n" +
  "    vec2 ar = vec2(box_size.x / box_size.y, 1.0);\n" +
  "    vec2 centre = (floor(p / cell) + 0.5) * cell;\n" +
  "    float gray = dot(scene(centre / box_size, centre / s, U[0]), vec3(0.299, 0.587, 0.114));\n" +
  "    float boost = 0.0;\n" +
  "    if (U[3] > 0.001) {\n" +
  "        vec2 m = vec2(U[1], U[2]) * s / box_size;\n" +
  "        float halo = smoothstep(0.32, 0.0, length((uv - m) * ar));\n" +
  "        float fade = smoothstep(0.18, 0.42, length((uv - 0.5) * ar));\n" +
  "        boost = halo * U[3] * fade;\n" +
  "        gray = clamp(gray + boost * 0.9, 0.0, 1.0);\n" +
  "    }\n" +
  "    float n = 0.0;\n" +
  "    if (gray > 0.05) n = 4194304.0;\n" +
  "    if (gray > 0.15) n = 131200.0;\n" +
  "    if (gray > 0.25) n = 4329604.0;\n" +
  "    if (gray > 0.35) n = 14815374.0;\n" +
  "    if (gray > 0.45) n = 4357252.0;\n" +
  "    if (gray > 0.55) n = 15255086.0;\n" +
  "    if (gray > 0.65) n = 4532014.0;\n" +
  "    if (gray > 0.75) n = 11512810.0;\n" +
  "    if (gray > 0.85) n = 27141542.0;\n" +
  "    float ch = character(n, mod(p, cell) / cell * 2.0 - 1.0);\n" +
  "    vec3 green = vec3(0.180, 0.490, 0.310);\n" +
  "    vec3 col = green * (0.55 + gray * 1.35) * ch * gray * 1.5;\n" +
  "    col += green * boost * 0.45;\n" +
  "    float scan = pow(sin(p.y / s * 3.14159 * 2.0) * 0.5 + 0.5, 1.5) * 0.07 * 0.15;\n" +
  "    col -= scan;\n" +
  "    col *= clamp(1.0 - length(uv - 0.5) * 0.28 * 1.2, 0.0, 1.0);\n" +
  "    return vec4(max(col, vec3(0.0)), 1.0);\n" +
  "}\n" +
  ""
