// Machine-extracted GLSL sources (verbatim bytes from upstream demo).

const NAV_BG : String =   "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = p / box_size;\n" +
  "    float w = 0.5 + 0.5 * sin(uv.x * 9.0 + U[0] * 2.0 + sin(uv.y * 5.0 + U[0]));\n" +
  "    vec3 a = vec3(0.16, 0.36, 0.55); vec3 b = vec3(0.55, 0.82, 0.95);\n" +
  "    vec3 c = mix(a, b, uv.y * 0.8 + w * 0.2);\n" +
  "    return vec4(c * (0.85 + 0.15 * w), 1.0);\n" +
  "}"
