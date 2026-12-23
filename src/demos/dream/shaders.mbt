// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const WORLD : String =   "\n" +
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
  "\n" +
  "// an almond eye at c, w wide, looking towards m; open 0..1. rgb, and its coverage in a\n" +
  "vec4 eye(vec2 q, vec2 c, float w, vec2 m, float open) {\n" +
  "    vec2 d = (q - c) / w;\n" +
  "    float lid = open * 0.44 * (1.0 - d.x * d.x);\n" +
  "    float within = step(abs(d.x), 1.0);\n" +
  "    float inside = smoothstep(0.03, -0.03, abs(d.y) - lid) * within;\n" +
  "    vec2 to = (m - c) / w;\n" +
  "    vec2 look = to / (1.0 + length(to)) * vec2(0.55, 0.3);\n" +
  "    vec2 ir = d - look;\n" +
  "    vec3 col = vec3(1.0, 0.97, 0.99);\n" +
  "    col = mix(col, vec3(0.62, 0.74, 1.0), smoothstep(0.31, 0.27, length(ir)));\n" +
  "    col = mix(col, vec3(0.42, 0.5, 0.95), smoothstep(0.2, 0.31, length(ir)) * smoothstep(0.31, 0.29, length(ir)));\n" +
  "    col = mix(col, vec3(0.07, 0.05, 0.14), smoothstep(0.13, 0.1, length(ir)));\n" +
  "    col = mix(col, vec3(1.0), smoothstep(0.06, 0.03, length(ir - vec2(-0.09, 0.09))));\n" +
  "    col = mix(col, vec3(0.85, 0.75, 0.9), smoothstep(0.0, -0.2, abs(d.y) - lid) * 0.0 + smoothstep(lid - 0.14, lid, abs(d.y)) * 0.35);\n" +
  "    float edge = smoothstep(0.06, 0.0, abs(abs(d.y) - lid)) * within * step(0.02, open);\n" +
  "    col = mix(col, vec3(0.36, 0.24, 0.48), edge * 0.85);\n" +
  "    return vec4(col, max(inside, edge * 0.85) * step(0.01, open + edge));\n" +
  "}\n" +
  "\n" +
  "vec3 field(vec2 uv, vec2 q, float asp, vec2 m, float t, float depth, float night) {\n" +
  "    float hz = 0.38;\n" +
  "    vec3 top = mix(vec3(0.70, 0.77, 1.0), vec3(0.09, 0.09, 0.27), night);\n" +
  "    vec3 mid = mix(vec3(1.0, 0.82, 0.93), vec3(0.50, 0.33, 0.62), night);\n" +
  "    vec3 low = mix(vec3(1.0, 0.96, 0.91), vec3(0.96, 0.66, 0.76), night);\n" +
  "    float s = clamp((uv.y - hz) / (1.0 - hz), 0.0, 1.0);\n" +
  "    vec3 sky = mix(low, mid, smoothstep(0.0, 0.35, s));\n" +
  "    sky = mix(sky, top, smoothstep(0.3, 1.0, s));\n" +
  "    // stars and a moon at night\n" +
  "    vec2 sg = q * 70.0;\n" +
  "    float star = step(0.985, hash(floor(sg))) * smoothstep(0.32, 0.0, length(fract(sg) - 0.5))\n" +
  "               * (0.55 + 0.45 * sin(t * 2.0 + hash(floor(sg) + 3.0) * 30.0));\n" +
  "    sky += night * star * smoothstep(0.1, 0.5, s);\n" +
  "    float md = length(q - vec2(asp * 0.2, 0.8));\n" +
  "    sky += night * vec3(1.0, 0.8, 0.92) * 0.28 * exp(-md * 7.0);\n" +
  "    sky = mix(sky, vec3(1.0, 0.97, 0.9), night * smoothstep(0.072, 0.066, md));\n" +
  "    // the rainbow\n" +
  "    float rd = length(q - vec2(asp * 0.64, hz - 0.14));\n" +
  "    float band = (rd - 0.44) / 0.11;\n" +
  "    vec3 rb = mix(0.5 + 0.5 * cos(6.2831 * (band * 0.85 + vec3(0.0, 0.33, 0.67))), vec3(1.0), 0.42);\n" +
  "    float rw = smoothstep(0.0, 0.12, band) * smoothstep(1.0, 0.88, band) * smoothstep(hz, hz + 0.12, uv.y);\n" +
  "    sky = mix(sky, rb, rw * 0.5 * (1.0 - night * 0.65));\n" +
  "    // clouds: warped further the deeper you are, parting around the pointer\n" +
  "    vec2 away = q - m;\n" +
  "    float pd = length(away);\n" +
  "    vec2 cq = q * vec2(1.5, 3.2) + vec2(t * 0.02, 0.0) + away / (pd + 1e-3) * 0.3 * exp(-pd * 7.0);\n" +
  "    float warp = fbm(cq * 0.7 + t * 0.03) * (0.5 + depth * 1.8);\n" +
  "    float cl = fbm(cq + warp);\n" +
  "    float cloud = smoothstep(0.5, 0.78, cl) * smoothstep(hz, hz + 0.22, uv.y);\n" +
  "    vec3 cc = mix(vec3(1.0, 0.98, 1.0), vec3(0.78, 0.68, 0.96), night);\n" +
  "    cc = mix(cc, mix(vec3(1.0, 0.8, 0.9), vec3(0.48, 0.38, 0.7), night), smoothstep(0.75, 0.52, cl) * 0.6);\n" +
  "    sky = mix(sky, cc, cloud * 0.93);\n" +
  "    vec3 col = sky;\n" +
  "    // the checkerboard floor, running to the horizon (it creeps towards you when deep)\n" +
  "    if (uv.y < hz) {\n" +
  "        float dy = hz - uv.y;\n" +
  "        float z = 0.12 / dy;\n" +
  "        vec2 f = vec2((uv.x - 0.5) * asp * z, z + t * 0.12 * depth);\n" +
  "        float chk = mod(floor(f.x * 9.0) + floor(f.y * 9.0), 2.0);\n" +
  "        vec3 fl = mix(mix(vec3(1.0, 0.84, 0.93), vec3(0.42, 0.32, 0.6), night), mix(vec3(0.99, 0.98, 1.0), vec3(0.2, 0.17, 0.36), night), chk);\n" +
  "        fl *= 0.9 + 0.1 * smoothstep(0.0, 0.3, dy);\n" +
  "        col = mix(fl, low, exp(-dy * 10.0));\n" +
  "        // the pointer's glow, reflected\n" +
  "        col += vec3(1.0, 0.85, 0.95) * 0.1 * exp(-length(vec2(q.x - m.x, (uv.y - (2.0 * hz - m.y)) * 2.0)) * 8.0) * step(hz, m.y);\n" +
  "    }\n" +
  "    col += vec3(1.0, 0.86, 0.96) * 0.16 * exp(-pd * pd * 28.0);\n" +
  "    return col;\n" +
  "}\n" +
  "\n" +
  "vec3 pool(vec2 uv, vec2 q, float asp, vec2 m, float t, float depth) {\n" +
  "    float hz = 0.42;\n" +
  "    vec3 col;\n" +
  "    vec2 dc = q - vec2(asp * 0.5, hz);\n" +
  "    if (uv.y >= hz) {\n" +
  "        vec2 g = vec2(q.x, uv.y) * 26.0;\n" +
  "        vec2 f = abs(fract(g) - 0.5);\n" +
  "        vec3 tile = mix(vec3(0.80, 0.95, 0.98), vec3(0.93, 1.0, 1.0), hash(floor(g)) * 0.35);\n" +
  "        col = mix(tile, vec3(0.62, 0.82, 0.86), smoothstep(0.44, 0.5, max(f.x, f.y)));\n" +
  "        col *= 0.88 + 0.16 * smoothstep(0.45, 1.0, uv.y);\n" +
  "        // a doorway in the far wall, lit from somewhere else\n" +
  "        float inside = max(step(abs(dc.x), 0.075) * step(dc.y, 0.2), step(length(dc - vec2(0.0, 0.2)), 0.075));\n" +
  "        vec3 beyond = mix(vec3(0.16, 0.36, 0.42), vec3(0.75, 0.98, 1.0), smoothstep(0.0, 0.28, dc.y) * 0.4 + 0.25 * sin(t * 0.5) * 0.2);\n" +
  "        col = mix(col, beyond, inside);\n" +
  "        // light caustics dancing on the wall\n" +
  "        vec2 zz = q * 9.0 + t * 0.25;\n" +
  "        float k = 0.0;\n" +
  "        for (int i = 0; i < 3; i++) { zz = vec2(zz.x + sin(zz.y + t * 0.6), zz.y + cos(zz.x - t * 0.5)); k += 1.0 / (1.0 + 25.0 * abs(sin(zz.x) * sin(zz.y))); }\n" +
  "        col += vec3(0.85, 1.0, 1.0) * pow(k / 3.0, 2.0) * 0.25 * (1.0 - inside) * smoothstep(0.75, 0.42, uv.y);\n" +
  "    } else {\n" +
  "        float dy = hz - uv.y;\n" +
  "        float z = 0.1 / dy;\n" +
  "        vec2 w = vec2((uv.x - 0.5) * asp * z, z);\n" +
  "        vec2 zz = w * 3.0 + t * 0.2;\n" +
  "        float k = 0.0;\n" +
  "        for (int i = 0; i < 3; i++) { zz = vec2(zz.x + sin(zz.y + t * 0.7), zz.y + cos(zz.x - t * 0.6)); k += 1.0 / (1.0 + 20.0 * abs(sin(zz.x) * sin(zz.y))); }\n" +
  "        vec3 water = mix(vec3(0.33, 0.83, 0.9), vec3(0.6, 0.95, 1.0), smoothstep(0.0, 0.3, dy));\n" +
  "        water += vec3(0.9, 1.0, 1.0) * pow(k / 3.0, 2.0) * 0.55;\n" +
  "        vec2 g = fract(w * 2.0 + 0.03 * sin(t + w.y * 4.0));\n" +
  "        water -= 0.06 * smoothstep(0.44, 0.5, max(abs(g.x - 0.5), abs(g.y - 0.5)));\n" +
  "        // the doorway, reflected and wobbling\n" +
  "        float rx = dc.x + 0.006 * sin(uv.y * 120.0 + t * 2.0);\n" +
  "        float refl = step(abs(rx), 0.075) * step(dy, 0.2);\n" +
  "        water = mix(water, vec3(0.2, 0.45, 0.5), refl * 0.5);\n" +
  "        col = mix(water, vec3(0.82, 0.96, 0.98), exp(-dy * 14.0));\n" +
  "    }\n" +
  "    col += vec3(0.8, 1.0, 1.0) * 0.14 * exp(-length(q - m) * length(q - m) * 28.0);\n" +
  "    return col;\n" +
  "}\n" +
  "\n" +
  "vec3 eyes(vec3 c, float id, vec2 q, float asp, vec2 m, float t, float depth, float blink) {\n" +
  "    bool rooms = id > 0.5 && id < 1.5;\n" +
  "    for (int i = 0; i < 5; i++) {\n" +
  "        float fi = float(i);\n" +
  "        vec2 pos = vec2(asp * (0.1 + 0.2 * fi), 0.6 + 0.24 * fract(fi * 0.618 + 0.3));\n" +
  "        pos += vec2(sin(t * 0.3 + fi * 2.0), cos(t * 0.27 + fi)) * 0.012;\n" +
  "        float w = 0.034 + 0.026 * fract(fi * 0.37 + 0.5);\n" +
  "        float vis = smoothstep(0.08 + fi * 0.16, 0.22 + fi * 0.16, depth);\n" +
  "        if (rooms) {\n" +
  "            if (i > 0) break;\n" +
  "            pos = vec2(asp * 0.5, 0.53);\n" +
  "            w = 0.045;\n" +
  "            vis = smoothstep(0.3, 0.55, depth);\n" +
  "        }\n" +
  "        float ph = fract(t / (4.0 + fi * 1.3) + fi * 0.21);\n" +
  "        float open = smoothstep(0.0, 0.05, abs(ph - 0.97)) * vis;\n" +
  "        if (blink >= 0.0 && blink < 0.45) open *= smoothstep(0.0, 0.16, abs(blink - 0.16));\n" +
  "        vec4 e = eye(q, pos, w, m, open);\n" +
  "        c = mix(c, e.rgb, e.a * vis);\n" +
  "    }\n" +
  "    return c;\n" +
  "}\n" +
  "\n" +
  "vec3 place(float id, vec2 uv, float asp, vec2 m, float t, float depth, float blink) {\n" +
  "    vec2 q = vec2(uv.x * asp, uv.y);\n" +
  "    vec3 c;\n" +
  "    if (id < 0.5) c = field(uv, q, asp, m, t, depth, 0.0);\n" +
  "    else if (id < 1.5) c = pool(uv, q, asp, m, t, depth);\n" +
  "    else c = field(uv, q, asp, m, t, depth, 1.0);\n" +
  "    return eyes(c, id, q, asp, m, t, depth, blink);\n" +
  "}\n" +
  "\n" +
  "vec3 world(vec2 uv, float asp, vec2 m, float t, float depth, float blink) {\n" +
  "    float k = U[5];\n" +
  "    if (k <= 0.0) return place(U[3], uv, asp, m, t, depth, blink);\n" +
  "    if (k >= 1.0) return place(U[4], uv, asp, m, t, depth, blink);\n" +
  "    vec3 a = place(U[3], uv, asp, m, t, depth, blink);\n" +
  "    vec3 b = place(U[4], uv, asp, m, t, depth, blink);\n" +
  "    return mix(mix(a, b, smoothstep(0.35, 0.65, k)), vec3(1.0, 0.97, 1.0), sin(k * 3.14159) * 0.9);\n" +
  "}\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = p / box_size; uv.y = 1.0 - uv.y;\n" +
  "    float asp = box_size.x / box_size.y;\n" +
  "    float t = U[0];\n" +
  "    vec2 m = vec2(U[1] * asp, U[2]);\n" +
  "    float depth = U[6];\n" +
  "    float wake = U[7] >= 0.0 ? exp(-U[7] * 2.5) : 0.0;\n" +
  "    // the tape: lines jitter, a tracking band rolls up, waking tears it\n" +
  "    float row = floor(p.y / 3.0);\n" +
  "    float jit = (hash(vec2(row, floor(t * 12.0))) - 0.5) * 0.003 * (0.3 + depth);\n" +
  "    float roll = smoothstep(0.03, 0.0, abs(fract(uv.y * 0.6 - t * 0.07) - 0.5));\n" +
  "    jit += roll * 0.008 * (0.4 + depth);\n" +
  "    jit += wake * (hash(vec2(row, floor(t * 30.0))) - 0.5) * 0.09;\n" +
  "    vec2 u = uv + vec2(jit, 0.0);\n" +
  "    float ca = 0.0012 + 0.004 * depth + wake * 0.02;\n" +
  "    float blink = U[8];\n" +
  "    vec3 c = vec3(world(u + vec2(ca, 0.0), asp, m, t, depth, blink).r,\n" +
  "                  world(u, asp, m, t, depth, blink).g,\n" +
  "                  world(u - vec2(ca, 0.0), asp, m, t, depth, blink).b);\n" +
  "    // soft bloom and a pastel lift\n" +
  "    c += max(c - 0.78, 0.0) * 0.7;\n" +
  "    c = mix(c, vec3(dot(c, vec3(0.333))), 0.08) * 0.93 + 0.07;\n" +
  "    c += roll * 0.05;\n" +
  "    // a ring where the sky was touched\n" +
  "    if (blink >= 0.0) {\n" +
  "        float d = length((uv - vec2(U[9], U[10])) * vec2(asp, 1.0));\n" +
  "        c += vec3(1.0, 0.9, 1.0) * smoothstep(0.012, 0.0, abs(d - blink * 0.5)) * exp(-blink * 2.2);\n" +
  "    }\n" +
  "    c = mix(c, vec3(1.0), wake * 0.85);\n" +
  "    c *= 0.965 + 0.035 * sin(p.y * 3.14159);\n" +
  "    c *= 1.0 - 0.32 * pow(length(uv - 0.5) * 1.25, 2.0);\n" +
  "    c += (hash(p + fract(t) * 91.0) - 0.5) * (0.05 + 0.05 * depth);\n" +
  "    return vec4(clamp(c, 0.0, 1.0), 1.0);\n" +
  "}\n" +
  ""

const WAVE : String =   "are you still dreaming?"
