// Machine-extracted GLSL sources (verbatim bytes from upstream demo).

const ORBS : String =   "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = p / box_size; float a = box_size.x / box_size.y;\n" +
  "    vec2 q = uv * vec2(a, 1.0);\n" +
  "    vec3 c = vec3(0.02, 0.03, 0.08);\n" +
  "    float t = U[0];\n" +
  "    c += vec3(1.0, 0.3, 0.5) * 0.06 / (0.02 + distance(q, vec2(a * (0.5 + 0.35 * sin(t * 0.3)), 0.5 + 0.3 * cos(t * 0.25))));\n" +
  "    c += vec3(0.2, 0.6, 1.0) * 0.06 / (0.02 + distance(q, vec2(a * (0.5 + 0.35 * sin(t * 0.3 + 1.7)), 0.5 + 0.3 * cos(t * 0.25 + 2.3))));\n" +
  "    c += vec3(0.4, 1.0, 0.5) * 0.06 / (0.02 + distance(q, vec2(a * (0.5 + 0.35 * sin(t * 0.3 + 3.4)), 0.5 + 0.3 * cos(t * 0.25 + 4.6))));\n" +
  "    c += vec3(1.0, 0.8, 0.2) * 0.06 / (0.02 + distance(q, vec2(a * (0.5 + 0.35 * sin(t * 0.3 + 5.1)), 0.5 + 0.3 * cos(t * 0.25 + 6.9))));\n" +
  "    float g = step(0.97, fract(uv.x * 30.0)) + step(0.97, fract(uv.y * 30.0 * (1.0 / a)));\n" +
  "    return vec4(c + 0.03 * g, 1.0);\n" +
  "}"
