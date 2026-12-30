// Machine-extracted GLSL sources (verbatim bytes from upstream demo).

const WATER : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float pulse = U[1];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    vec2 q = vec2(uv.x * box_size.x / box_size.y, uv.y);\n" +
  "    // depth: shallow cyan under the surface, deep blue below\n" +
  "    vec3 c = mix(vec3(0.32, 0.95, 1.0), vec3(0.04, 0.55, 0.96), smoothstep(0.0, 0.5, uv.y));\n" +
  "    c = mix(c, vec3(0.0, 0.13, 0.72), smoothstep(0.45, 1.0, uv.y));\n" +
  "    // the room far behind the water: pale pillars and a rail, swaying with the refraction\n" +
  "    float sway = 0.012 * sin(uv.y * 14.0 + t * 0.9);\n" +
  "    float pillar = smoothstep(0.035, 0.0, abs(fract((q.x + sway) * 1.6 + 0.15) - 0.5) - 0.06);\n" +
  "    float rail = smoothstep(0.01, 0.0, abs(uv.y - 0.56 - 0.05 * sin(q.x * 1.7) + sway));\n" +
  "    c = mix(c, c * 1.18 + 0.05, (0.3 * pillar + 0.25 * rail) * smoothstep(0.15, 0.6, uv.y));\n" +
  "    // caustics, brightest near the surface\n" +
  "    vec2 z = q * 5.5 + vec2(t * 0.15, t * 0.1);\n" +
  "    float k = 0.0;\n" +
  "    for (int i = 0; i < 3; i++) {\n" +
  "        z = vec2(z.x + sin(z.y + t * 0.6), z.y + cos(z.x - t * 0.5));\n" +
  "        k += 1.0 / (1.0 + 30.0 * abs(sin(z.x) * sin(z.y)));\n" +
  "    }\n" +
  "    c += vec3(0.55, 0.95, 1.0) * pow(k / 3.0, 2.0) * (1.0 - smoothstep(0.0, 0.75, uv.y)) * 0.9;\n" +
  "    // light shafts from the surface\n" +
  "    float shaft = (0.5 + 0.5 * sin(q.x * 8.0 + q.y * 3.0 + 2.0 * sin(t * 0.25))) * (0.5 + 0.5 * sin(q.x * 21.0 - q.y * 4.0 + t * 0.35));\n" +
  "    c += vec3(0.6, 0.95, 1.0) * pow(shaft, 3.0) * 0.22 * (1.0 - uv.y);\n" +
  "    // motes rising\n" +
  "    vec2 g = q * vec2(16.0, 9.0) + vec2(0.0, t * 0.5);\n" +
  "    vec2 id = floor(g);\n" +
  "    vec2 f = fract(g) - 0.5 - (vec2(hash(id + 1.3), hash(id + 2.1)) - 0.5) * 0.6;\n" +
  "    c += step(0.86, hash(id)) * smoothstep(0.07, 0.0, length(f)) * 0.4;\n" +
  "    // a confirm lights the water for a moment\n" +
  "    if (pulse >= 0.0) c += vec3(0.25, 0.3, 0.35) * exp(-pulse * 7.0);\n" +
  "    c += (hash(p + fract(t) * 17.0) - 0.5) * 0.025;\n" +
  "    return vec4(clamp(c, 0.0, 1.0), 1.0);\n" +
  "}\n" +
  ""
