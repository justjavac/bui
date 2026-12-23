// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const METAL : String =   "\n" +
  "float chrome(float x) {\n" +
  "    float f = fract(x);\n" +
  "    // the reference's chrome ramp: bright, mid, bright, dark, bright, mid, bright\n" +
  "    return 0.72 + 0.25 * cos(6.2831 * 3.0 * f + 0.35 * sin(6.2831 * f)) + 0.05 * cos(6.2831 * f);\n" +
  "}\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float s = box_size.x / max(U[3], 1.0);\n" +
  "    float a = clamp(U[1], 0.0, 1.0);\n" +
  "    float sc = mix(0.94, 1.0, a);\n" +
  "    vec2 half = box_size * 0.5 * sc;\n" +
  "    float r = U[2] * s * sc;\n" +
  "    vec2 d = abs(p - box_size * 0.5) - half + r;\n" +
  "    float sd = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;\n" +
  "    float mask = clamp(0.5 - sd, 0.0, 1.0);\n" +
  "    vec2 c = (p - box_size * 0.5) / (box_size.y * sc);\n" +
  "    float t = U[0];\n" +
  "    vec2 w = c;\n" +
  "    w += 0.13 * vec2(sin(c.y * 3.1 + t * 0.55), cos(c.x * 2.7 - t * 0.45));\n" +
  "    w += 0.05 * vec2(sin(c.y * 7.3 - t * 0.9 + c.x * 2.0), cos(c.x * 6.1 + t * 0.7 - c.y));\n" +
  "    float stripe = dot(w, vec2(0.342, 0.94)) * 2.2 + 0.35 * length(w) + 0.05 * t;\n" +
  "    float blur = 1.0 - a;\n" +
  "    vec3 col = vec3(chrome(stripe + 0.035), chrome(stripe), chrome(stripe - 0.035));\n" +
  "    col = mix(col, vec3(0.8), blur * 0.85);\n" +
  "    col += pow(max(col.g - 0.88, 0.0) * 8.0, 2.0) * 0.12;\n" +
  "    col *= vec3(0.97, 0.98, 1.0) * (0.78 + 0.22 * (1.0 - length(c) * 1.1));\n" +
  "    float alpha = mask * a;\n" +
  "    return vec4(col * alpha, alpha);\n" +
  "}\n" +
  ""

const CMD : String =   "npx start @maraoki"
