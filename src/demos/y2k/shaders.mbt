// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const CHROME : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "\n" +
  "float field(vec2 q, float t, float a, vec2 m) {\n" +
  "    float f = 0.0;\n" +
  "    for (int i = 0; i < 6; i++) {\n" +
  "        float k = float(i);\n" +
  "        vec2 c = vec2(a * (0.5 + 0.36 * sin(t * 0.21 * (1.0 + k * 0.13) + k * 1.7)),\n" +
  "                      0.5 + 0.3 * cos(t * 0.17 * (1.0 + k * 0.11) + k * 2.9));\n" +
  "        float r = 0.1 + 0.04 * sin(k * 3.1 + t * 0.3);\n" +
  "        vec2 d = q - c;\n" +
  "        f += r * r / (dot(d, d) + 0.0015);\n" +
  "    }\n" +
  "    if (m.x >= 0.0) { vec2 d = q - m; f += 0.011 / (dot(d, d) + 0.0015); }\n" +
  "    return f;\n" +
  "}\n" +
  "\n" +
  "vec3 irid(float k) { return 0.5 + 0.5 * cos(6.2831853 * (k + vec3(0.0, 0.33, 0.67))); }\n" +
  "\n" +
  "// what the chrome reflects: sky above, a dark floor below, a bright horizon and two studio lights\n" +
  "vec3 env(vec3 r) {\n" +
  "    float up = -r.y;\n" +
  "    vec3 sky = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.97, 1.0), smoothstep(0.0, 0.9, up));\n" +
  "    vec3 ground = mix(vec3(0.08, 0.1, 0.25), vec3(0.42, 0.48, 0.66), smoothstep(-0.9, 0.0, up));\n" +
  "    vec3 c = up > 0.0 ? sky : ground;\n" +
  "    c += smoothstep(0.05, 0.0, abs(up - 0.02)) * 0.7;\n" +
  "    c += pow(max(0.0, dot(r, normalize(vec3(-0.5, -0.6, 0.6)))), 30.0) * 1.6;\n" +
  "    c += pow(max(0.0, dot(r, normalize(vec3(0.7, -0.2, 0.7)))), 60.0) * 0.8;\n" +
  "    return c;\n" +
  "}\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float mood = U[1]; float buzz = U[4]; float sent = U[5];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    float a = box_size.x / box_size.y;\n" +
  "    vec2 q = vec2(uv.x * a, uv.y);\n" +
  "    // a buzz shakes the world\n" +
  "    if (buzz >= 0.0) q.x += sin(q.y * 34.0 + t * 70.0) * 0.012 * exp(-buzz * 4.0);\n" +
  "    vec2 m = U[2] >= 0.0 ? vec2(U[2] * a, U[3]) : vec2(-1.0);\n" +
  "\n" +
  "    // the backdrop: a silver-lilac sky, rings, a perspective grid running to the horizon\n" +
  "    vec3 tint = irid(mood * 0.8 + 0.55);\n" +
  "    vec3 c = mix(vec3(0.82, 0.9, 1.0), vec3(0.93, 0.86, 1.0), uv.y);\n" +
  "    c = mix(c, c * (0.75 + 0.35 * tint), 0.35);\n" +
  "    float ring = abs(fract(length(q - vec2(a * 0.83, 0.2)) * 9.0 - t * 0.15) - 0.5);\n" +
  "    c += 0.05 * smoothstep(0.06, 0.0, ring - 0.44);\n" +
  "    if (uv.y > 0.64) {\n" +
  "        float z = 1.0 / (uv.y - 0.6);\n" +
  "        float gx = abs(fract((uv.x - 0.5) * z * 1.6) - 0.5);\n" +
  "        float gz = abs(fract(z * 0.8 - t * 0.35) - 0.5);\n" +
  "        float grid = smoothstep(0.04 * z * 0.3, 0.0, min(gx, gz) - 0.01);\n" +
  "        c = mix(c, vec3(0.35, 0.55, 1.0), grid * 0.45 * smoothstep(0.64, 0.8, uv.y));\n" +
  "    }\n" +
  "\n" +
  "    // the chrome: metaballs, shaded by their slope (1 - 1/f keeps the slope bounded)\n" +
  "    float f = field(q, t, a, m);\n" +
  "    if (f > 0.9) {\n" +
  "        float e = 0.002;\n" +
  "        float s = 1.0 - 1.0 / f;\n" +
  "        float sx = 1.0 - 1.0 / field(q + vec2(e, 0.0), t, a, m);\n" +
  "        float sy = 1.0 - 1.0 / field(q + vec2(0.0, e), t, a, m);\n" +
  "        vec2 g = vec2(sx - s, sy - s) / e;\n" +
  "        vec3 n = normalize(vec3(-g * 0.09, 1.0));\n" +
  "        // the eye looks a little down onto the chrome, so its flat tops catch the sky\n" +
  "        vec3 r = reflect(normalize(vec3(0.0, 0.45, -1.0)), n);\n" +
  "        vec3 ch = env(r);\n" +
  "        float fres = pow(1.0 - n.z, 2.0);\n" +
  "        vec3 film = irid(n.x * 0.6 - n.y * 0.4 + mood + t * 0.03);\n" +
  "        ch = mix(ch, ch * film * 1.5, 0.35 + 0.4 * fres);\n" +
  "        if (sent >= 0.0) ch += vec3(0.6, 0.8, 1.0) * exp(-sent * 5.0) * 0.5;\n" +
  "        c = mix(c, ch, smoothstep(0.96, 1.04, f));\n" +
  "    }\n" +
  "    c += (hash(p + fract(t) * 37.0) - 0.5) * 0.02;\n" +
  "    return vec4(clamp(c, 0.0, 1.0), 1.0);\n" +
  "}\n" +
  ""
