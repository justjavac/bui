// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const SKY : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "float noise(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);\n" +
  "}\n" +
  "float fbm(vec2 p) {\n" +
  "    float v = 0.0; float a = 0.5;\n" +
  "    for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }\n" +
  "    return v;\n" +
  "}\n" +
  "// one layer of blades: n per screen height, tips no higher than `top`, swaying with the wind\n" +
  "float blades(vec2 q, float y, float n, float top, float seed, float t) {\n" +
  "    float h = clamp(1.0 - y, 0.0, 1.0);\n" +
  "    float wind = 0.5 + 0.5 * sin(t * 0.7 + q.x * 1.3 + seed);\n" +
  "    float x = q.x * n + (0.6 * sin(t * 1.6 + q.x * 2.7 + seed) * wind + 0.4) * h * n * 0.09;\n" +
  "    float id = floor(x); float f = fract(x) - 0.5;\n" +
  "    float r = hash(vec2(id, seed));\n" +
  "    float tip = top + 0.16 * r;\n" +
  "    float lean = (r - 0.5) * 1.6 * (y - tip) / max(1.0 - tip, 0.01);\n" +
  "    float w = 0.46 * smoothstep(tip, 1.05, y);\n" +
  "    return step(tip, y) * smoothstep(w, w * 0.55, abs(f - lean * 0.5));\n" +
  "}\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float beat = U[1];\n" +
  "    vec2 uv = p / box_size; float a = box_size.x / box_size.y;\n" +
  "    vec2 q = vec2(uv.x * a, uv.y);\n" +
  "    // sky: deep blue up top, pale at the horizon\n" +
  "    vec3 c = mix(vec3(0.07, 0.36, 0.86), vec3(0.55, 0.83, 1.0), smoothstep(0.0, 0.78, uv.y));\n" +
  "    // clouds, thinning towards the horizon\n" +
  "    float cl = fbm(q * vec2(2.4, 5.0) + vec2(t * 0.018, 0.0));\n" +
  "    float cl2 = fbm(q * vec2(5.0, 9.0) + vec2(t * 0.03, 3.0));\n" +
  "    float cloud = smoothstep(0.52, 0.78, cl * 0.8 + cl2 * 0.3) * (1.0 - smoothstep(0.2, 0.68, uv.y));\n" +
  "    c = mix(c, vec3(0.97, 0.99, 1.0), cloud * 0.9);\n" +
  "    // the sun, its rays and the lens ghosts running through the middle\n" +
  "    vec2 sp = vec2(0.9 * a, 0.12);\n" +
  "    vec2 dv = q - sp; float d = length(dv);\n" +
  "    float ang = atan2(dv.y, dv.x);\n" +
  "    c += vec3(1.0, 0.97, 0.86) * (0.018 / (d + 0.012)) * (1.0 + 0.25 * beat);\n" +
  "    c += vec3(1.0, 0.95, 0.8) * pow(0.5 + 0.5 * sin(ang * 14.0 + t * 0.15), 10.0) * exp(-d * 2.6) * 0.35;\n" +
  "    vec2 axis = vec2(0.5 * a, 0.5) - sp;\n" +
  "    for (int k = 1; k < 4; k++) {\n" +
  "        float fk = float(k);\n" +
  "        vec2 g = sp + axis * (0.55 * fk);\n" +
  "        float gr = 0.03 + 0.025 * fk;\n" +
  "        float ring = smoothstep(gr, gr * 0.7, length(q - g)) * 0.06;\n" +
  "        c += vec3(0.6, 0.9 - 0.1 * fk, 1.0) * ring;\n" +
  "    }\n" +
  "    // a meadow: the hill, then three layers of blades, far to near\n" +
  "    float hill = 0.74 + 0.04 * sin(q.x * 2.1 + 0.4) + 0.025 * sin(q.x * 5.7 + 1.0);\n" +
  "    float field = smoothstep(hill - 0.004, hill + 0.004, uv.y);\n" +
  "    vec3 grass = mix(vec3(0.55, 0.86, 0.25), vec3(0.12, 0.45, 0.05), smoothstep(hill, 1.0, uv.y));\n" +
  "    c = mix(c, grass, field);\n" +
  "    float b1 = blades(q, uv.y, 70.0, hill - 0.05, 1.0, t);\n" +
  "    c = mix(c, vec3(0.42, 0.78, 0.18) * (0.75 + 0.35 * uv.y), b1 * 0.9);\n" +
  "    float b2 = blades(q, uv.y, 38.0, hill - 0.02, 2.0, t * 1.1);\n" +
  "    c = mix(c, vec3(0.3, 0.68, 0.1) * (0.8 + 0.3 * (1.0 - uv.y)), b2);\n" +
  "    float b3 = blades(q, uv.y, 17.0, 0.86, 3.0, t * 1.2);\n" +
  "    c = mix(c, vec3(0.2, 0.55, 0.08) + 0.12 * vec3(0.6, 0.8, 0.2) * smoothstep(0.86, 0.95, uv.y), b3);\n" +
  "    // droplets on the glass, upper right: dark rim, bright cap, a glint\n" +
  "    vec2 gq = q * 11.0;\n" +
  "    vec2 id = floor(gq); vec2 f = fract(gq) - 0.5;\n" +
  "    float hd = hash(id + 7.0);\n" +
  "    vec2 jit = (vec2(hash(id + 1.3), hash(id + 2.9)) - 0.5) * 0.5;\n" +
  "    float rad = 0.12 + 0.22 * hash(id + 4.4);\n" +
  "    float side = smoothstep(0.52, 0.8, uv.x) * (1.0 - smoothstep(0.55, 0.75, uv.y));\n" +
  "    if (hd > 0.7 && side > 0.0) {\n" +
  "        float dd = length(f - jit);\n" +
  "        float inside = smoothstep(rad, rad * 0.85, dd) * side;\n" +
  "        float rim = smoothstep(rad * 0.6, rad, dd) * inside;\n" +
  "        float glint = smoothstep(rad * 0.32, 0.0, length(f - jit + vec2(rad * 0.35, rad * 0.38)));\n" +
  "        c = mix(c, c * 1.12 + 0.06, inside);\n" +
  "        c -= rim * 0.1;\n" +
  "        c += glint * inside * 0.9;\n" +
  "    }\n" +
  "    // bubbles drifting up from the meadow\n" +
  "    vec2 bq = q * vec2(9.0, 6.0) + vec2(0.0, t * 0.12);\n" +
  "    vec2 bid = floor(bq); vec2 bf = fract(bq) - 0.5;\n" +
  "    float hb = hash(bid + 11.0);\n" +
  "    if (hb > 0.88) {\n" +
  "        float br = 0.12 + 0.12 * hash(bid + 5.0);\n" +
  "        float bd = length(bf - (vec2(hash(bid), hash(bid + 3.0)) - 0.5) * 0.4);\n" +
  "        float ring = smoothstep(br, br * 0.8, bd) - smoothstep(br * 0.8, br * 0.55, bd);\n" +
  "        c += vec3(0.85, 0.95, 1.0) * ring * 0.35 * smoothstep(0.95, 0.4, uv.y);\n" +
  "    }\n" +
  "    c *= 1.0 - 0.18 * length(uv - vec2(0.5, 0.45));\n" +
  "    c += (hash(p + fract(t) * 13.0) - 0.5) * 0.015;\n" +
  "    return vec4(clamp(c, 0.0, 1.0), 1.0);\n" +
  "}\n" +
  ""

const COVER : String =   "\n" +
  "vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.66, 0.33)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; vec2 uv = p / box_size;\n" +
  "    vec3 c = mix(vec3(1.0, 0.78, 0.55), vec3(0.2, 0.55, 0.95), smoothstep(0.1, 0.62, uv.y));\n" +
  "    c = mix(c, vec3(0.05, 0.3, 0.6) + 0.12 * sin(uv.x * 40.0 + t * 2.0 * U[2]) * smoothstep(0.62, 1.0, uv.y),\n" +
  "            smoothstep(0.6, 0.64, uv.y));\n" +
  "    vec2 o = uv - vec2(0.5, 0.48);\n" +
  "    float d = length(o);\n" +
  "    float r = 0.3;\n" +
  "    if (d < r) {\n" +
  "        float a = atan2(o.y, o.x) + t * 0.6 * U[2];\n" +
  "        float sw = 0.5 + 0.5 * sin(a * 3.0 + d * 22.0 - t * 1.5 * U[2]);\n" +
  "        vec3 inner = mix(hue(U[1] + d * 1.6 + 0.1 * sw), vec3(1.0), 0.25) * (0.75 + 0.35 * sw);\n" +
  "        float edge = smoothstep(r * 0.65, r, d);\n" +
  "        inner = mix(inner, vec3(0.75, 0.92, 1.0), edge * 0.6);\n" +
  "        inner += smoothstep(0.1, 0.0, length(o - vec2(-0.1, -0.12))) * 0.9;\n" +
  "        c = mix(c, inner, smoothstep(r, r - 0.006, d));\n" +
  "    }\n" +
  "    c += vec3(1.0, 0.9, 0.7) * 0.12 * smoothstep(0.5, 0.0, length(uv - vec2(0.15, 0.1)));\n" +
  "    // rounded corners (7% of the side)\n" +
  "    vec2 hb = box_size * 0.5; float rr = box_size.x * 0.07;\n" +
  "    vec2 qd = abs(p - hb) - hb + rr;\n" +
  "    float sd = length(max(qd, 0.0)) + min(max(qd.x, qd.y), 0.0) - rr;\n" +
  "    float alpha = clamp(0.5 - sd, 0.0, 1.0);\n" +
  "    return vec4(c * alpha, alpha);\n" +
  "}\n" +
  ""

const ARTIST : String =   "Mira Solenne"
