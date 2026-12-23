// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const NOISE : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "float vnoise(vec2 p) {\n" +
  "    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);\n" +
  "    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);\n" +
  "}\n" +
  "float fbm(vec2 p) {\n" +
  "    float s = 0.0; float a = 0.5;\n" +
  "    for (int i = 0; i < 5; i++) { s += a * vnoise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }\n" +
  "    return s;\n" +
  "}\n" +
  ""

const SCENE : String =   "\n" +
  "float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }\n" +
  "// rotations by a (cos, sin) from the CPU; rotx/rotz with a literal angle fold to constants\n" +
  "vec3 rz(vec3 p, float c, float s) { return vec3(c * p.x - s * p.y, s * p.x + c * p.y, p.z); }\n" +
  "vec3 ry(vec3 p, float c, float s) { return vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z); }\n" +
  "vec3 rotx(vec3 p, float a) { float c = cos(a); float s = sin(a); return vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z); }\n" +
  "vec3 rotz(vec3 p, float a) { return rz(p, cos(a), sin(a)); }\n" +
  "vec3 roty(vec3 p, float a) { return ry(p, cos(a), sin(a)); }\n" +
  "float box2(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r; }\n" +
  "float box3(vec3 p, vec3 b, float r) { vec3 d = abs(p) - b + r; return length(max(d, vec3(0.0))) + min(max(d.x, max(d.y, d.z)), 0.0) - r; }\n" +
  "float trap(vec2 p, float r1, float r2, float he) {\n" +
  "    vec2 k1 = vec2(r2, he); vec2 k2 = vec2(r2 - r1, 2.0 * he);\n" +
  "    p.x = abs(p.x);\n" +
  "    vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - he);\n" +
  "    vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);\n" +
  "    float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;\n" +
  "    return s * sqrt(min(dot(ca, ca), dot(cb, cb)));\n" +
  "}\n" +
  "vec3 sector(vec3 p, float n) {\n" +
  "    float sec = 6.2831853 / n; float a = atan2(p.z, p.x);\n" +
  "    float an = mod(a + sec * 0.5, sec) - sec * 0.5; float r = length(p.xz);\n" +
  "    return vec3(cos(an) * r, p.y, sin(an) * r);\n" +
  "}\n" +
  "\n" +
  "float pawn(vec3 p) {\n" +
  "    vec2 q = vec2(length(p.xz), p.y);\n" +
  "    float d = box2(q - vec2(0.0, 0.08), vec2(0.42, 0.08), 0.04);\n" +
  "    d = smin(d, length(q - vec2(0.37, 0.2)) - 0.07, 0.05);\n" +
  "    d = smin(d, trap(q - vec2(0.0, 0.55), 0.3, 0.12, 0.35), 0.08);\n" +
  "    d = smin(d, box2(q - vec2(0.0, 0.92), vec2(0.25, 0.035), 0.03), 0.05);\n" +
  "    d = smin(d, length(q - vec2(0.0, 1.17)) - 0.24, 0.05);\n" +
  "    return d;\n" +
  "}\n" +
  "float queen(vec3 p) {\n" +
  "    vec2 q = vec2(length(p.xz), p.y);\n" +
  "    float d = box2(q - vec2(0.0, 0.09), vec2(0.52, 0.09), 0.05);\n" +
  "    d = smin(d, length(q - vec2(0.44, 0.24)) - 0.08, 0.05);\n" +
  "    d = smin(d, box2(q - vec2(0.0, 0.36), vec2(0.4, 0.04), 0.03), 0.05);\n" +
  "    d = smin(d, trap(q - vec2(0.0, 0.95), 0.34, 0.13, 0.6), 0.12);\n" +
  "    d = smin(d, box2(q - vec2(0.0, 1.58), vec2(0.31, 0.035), 0.03), 0.06);\n" +
  "    d = smin(d, box2(q - vec2(0.0, 1.68), vec2(0.24, 0.03), 0.03), 0.04);\n" +
  "    d = smin(d, trap(q - vec2(0.0, 1.92), 0.15, 0.31, 0.2), 0.06);\n" +
  "    // the coronet's points (an angle per sample: only near the top)\n" +
  "    if (p.y > 1.8) d = smin(d, length(sector(p, 8.0) - vec3(0.29, 2.14, 0.0)) - 0.065, 0.04);\n" +
  "    return min(d, length(q - vec2(0.0, 2.3)) - 0.1);\n" +
  "}\n" +
  "float chip(vec3 p) {\n" +
  "    vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(0.45, 0.04);\n" +
  "    return min(max(d.x, d.y), 0.0) + length(max(d, vec2(0.0))) - 0.012;\n" +
  "}\n" +
  "float chipInk(vec3 p) {\n" +
  "    float a = atan2(p.z, p.x); float r = length(p.xz);\n" +
  "    float edge = step(0.5, fract(a * 6.0 / 6.2831853)) * step(0.33, r);\n" +
  "    float ring = step(abs(r - 0.27), 0.025);\n" +
  "    return max(edge, ring);\n" +
  "}\n" +
  "float clink(vec3 p) {\n" +
  "    vec3 q = vec3(p.x, max(abs(p.y) - 0.13, 0.0), p.z);\n" +
  "    return length(vec2(length(q.xy) - 0.17, q.z)) - 0.045;\n" +
  "}\n" +
  "// links along +y from 0 to len, every other one turned a quarter; whole links only, never cut\n" +
  "float chain(vec3 p, float len) {\n" +
  "    float ca = floor(p.y + 0.5); float cb = floor(p.y) + 0.5;\n" +
  "    float da = ca >= 0.0 && ca <= len ? clink(vec3(p.x, p.y - ca, p.z)) : 1e3;\n" +
  "    float db = cb >= 0.0 && cb <= len ? clink(vec3(p.z, p.y - cb, p.x)) : 1e3;\n" +
  "    return max(min(da, db), max(-p.y - 0.4, p.y - len - 0.4));\n" +
  "}\n" +
  "// a court card's face: an inner frame, a large diamond pip and two corner pips\n" +
  "float cardInk(vec2 c) {\n" +
  "    vec2 a = abs(c);\n" +
  "    float frame = step(abs(max(a.x - 0.25, a.y - 0.39)), 0.008);\n" +
  "    float pip = step(a.x / 0.11 + a.y / 0.16, 1.0);\n" +
  "    vec2 k = vec2(a.x - 0.25, a.y - 0.39);\n" +
  "    float corner = step(abs(k.x) / 0.03 + abs(k.y) / 0.045, 1.0) * step(0.0, c.x * c.y);\n" +
  "    return max(max(frame, pip), corner);\n" +
  "}\n" +
  "float crown(vec3 p) {\n" +
  "    vec2 q = vec2(length(p.xz), p.y);\n" +
  "    float d = box2(q - vec2(0.32, 0.08), vec2(0.03, 0.08), 0.02);\n" +
  "    vec3 c = sector(p, 6.0);\n" +
  "    vec3 pa = c - vec3(0.32, 0.14, 0.0); vec3 ba = vec3(0.05, 0.3, 0.0);\n" +
  "    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);\n" +
  "    d = min(d, length(pa - ba * h) - mix(0.05, 0.012, h));\n" +
  "    return min(d, length(c - vec3(0.375, 0.47, 0.0)) - 0.04);\n" +
  "}\n" +
  "\n" +
  "vec2 opU(vec2 a, vec2 b) { return a.x < b.x ? a : b; }\n" +
  "// the distance to a segment from the origin along `d`, `len` long: a capsule's core\n" +
  "float seg(vec3 q, vec3 d, float len) { return length(q - d * clamp(dot(q, d), 0.0, len)); }\n" +
  "\n" +
  "vec2 chipAt(vec3 p, vec3 c, float zc, float zs, float tilt, float yc, float ys) {\n" +
  "    vec3 q = p - c;\n" +
  "    float b = length(q) - 0.3;\n" +
  "    if (b > 0.2) return vec2(b, 3.0);\n" +
  "    q = ry(rotx(rz(q, zc, zs), tilt), yc, ys) / 0.55;\n" +
  "    return vec2(chip(q) * 0.55, 3.0 + 0.5 * chipInk(q));\n" +
  "}\n" +
  "\n" +
  "// Each object is first a cheap bound around its pivot; it is turned and measured only when near.\n" +
  "vec2 map(vec3 p) {\n" +
  "    vec2 res = vec2(1e5, 0.0);\n" +
  "    // the queen (material 1: white marble)\n" +
  "    vec3 q = p - vec3(QX, QY, QZ);\n" +
  "    float b = length(q - vec3(0.15, 1.1, 0.0)) - 1.6;\n" +
  "    res = opU(res, vec2(b > 0.2 ? b : queen(ry(rotx(rz(q, QC, QS), -0.1), QYC, QYS) / 0.95) * 0.95, 1.0));\n" +
  "    // the hanging piece and its chain (4: metal)\n" +
  "    vec3 h = rz(p - vec3(2.0, 4.9, 1.0), HC, HS);\n" +
  "    vec3 k = -rotz(h, 0.62);\n" +
  "    b = seg(k, vec3(0.0, 1.0, 0.0), 2.1) - 0.35;\n" +
  "    res = opU(res, vec2(b > 0.2 ? b : chain(k / 0.8, 2.6) * 0.8, 4.0));\n" +
  "    q = h - vec3(1.25, -2.05, 0.0);\n" +
  "    b = length(q) - 1.75;\n" +
  "    res = opU(res, vec2(b > 0.2 ? b : pawn(ry(rz(q, HPC, HPS), HYC, HYS) / 1.1) * 1.1, 1.0));\n" +
  "    // the far piece (2: dark marble)\n" +
  "    q = p - vec3(0.95, FY, 3.2);\n" +
  "    b = length(q) - 1.6;\n" +
  "    res = opU(res, vec2(b > 0.2 ? b : pawn(rotx(rz(q, FC, FS), 0.4) / 0.85) * 0.85, 2.0));\n" +
  "    // the pawn on the board, leaning on its rim\n" +
  "    q = p - vec3(1.1, 0.0, 1.0);\n" +
  "    b = length(q - vec3(0.0, 0.45, 0.0)) - 1.2;\n" +
  "    res = opU(res, vec2(b > 0.2 ? b : pawn((rz(q - vec3(0.33, 0.0, 0.0), BC, BS) + vec3(0.33, 0.0, 0.0)) / 0.75) * 0.75, 1.0));\n" +
  "    // poker chips (3, ink in the fraction)\n" +
  "    res = opU(res, chipAt(p, vec3(2.35, C0Y, -1.5), C0C, C0S, 1.25, C0YC, C0YS));\n" +
  "    res = opU(res, chipAt(p, vec3(2.63, C1Y, -1.35), C1C, C1S, 1.0, C1YC, C1YS));\n" +
  "    res = opU(res, chipAt(p, vec3(2.51, C2Y, -1.2), C2C, C2S, 0.75, C2YC, C2YS));\n" +
  "    q = p - vec3(1.9, 0.025, -0.4);\n" +
  "    b = length(q) - 0.3;\n" +
  "    if (b > 0.2) res = opU(res, vec2(b, 3.0));\n" +
  "    else { q = ry(q, CBC, CBS) / 0.55; res = opU(res, vec2(chip(q) * 0.55, 3.0 + 0.5 * chipInk(q))); }\n" +
  "    // the foreground chain, bottom left, bending as it sways\n" +
  "    q = p - vec3(-2.3, 2.3, -3.0);\n" +
  "    b = seg(q, vec3(0.69, -0.723, 0.0), 2.7) - 0.4;\n" +
  "    if (b > 0.2) res = opU(res, vec2(b, 4.0));\n" +
  "    else { q = rz(q, GC, GS); q = rotz(q, GBEND * q.y); res = opU(res, vec2(chain(q / 0.6, 4.4) * 0.48, 4.0)); }\n" +
  "    // crown (4) and card (5, ink in the fraction)\n" +
  "    q = p - vec3(-1.95, KY, -1.5);\n" +
  "    b = length(q) - 1.0;\n" +
  "    if (b > 0.2) return opU(res, vec2(b, 5.0));\n" +
  "    res = opU(res, vec2(crown(ry(rotz(rotx(q, 0.35), -0.3), KC, KS)), 4.0));\n" +
  "    vec3 cd = rotz(roty(q - vec3(-0.25, -0.35, 0.25), -0.35), 0.35);\n" +
  "    return opU(res, vec2(box3(cd, vec3(0.32, 0.46, 0.008), 0.03), 5.0 + 0.5 * cardInk(cd.xy)));\n" +
  "}\n" +
  "\n" +
  "// the tetrahedral gradient, as a loop: one `map` in the compiled shader, not four\n" +
  "vec3 normalAt(vec3 p) {\n" +
  "    vec3 n = vec3(0.0);\n" +
  "    for (int k = 0; k < int(TAPS); k++) {\n" +
  "        float f = float(k);\n" +
  "        vec3 e = 2.0 * vec3(mod(floor((f + 3.0) * 0.5), 2.0), mod(floor(f * 0.5), 2.0), mod(f, 2.0)) - 1.0;\n" +
  "        n += e * map(p + e * 0.0015).x;\n" +
  "    }\n" +
  "    return normalize(n);\n" +
  "}\n" +
  "\n" +
  "float march(vec3 ro, vec3 rd, float tmax, int steps, out float id) {\n" +
  "    float t = 0.05; id = -1.0;\n" +
  "    for (int i = 0; i < steps; i++) {\n" +
  "        vec2 h = map(ro + rd * t);\n" +
  "        if (h.x < 0.002 * t) { id = h.y; return t; }\n" +
  "        t += h.x * 0.9;\n" +
  "        if (t > tmax) break;\n" +
  "    }\n" +
  "    return -1.0;\n" +
  "}\n" +
  "\n" +
  "float shadow(vec3 ro, vec3 rd) {\n" +
  "    float r = 1.0; float t = 0.06;\n" +
  "    for (int i = 0; i < int(SHADOWS); i++) {\n" +
  "        float h = map(ro + rd * t).x;\n" +
  "        r = min(r, 9.0 * h / t);\n" +
  "        t += clamp(h, 0.08, 0.5);\n" +
  "        if (r < 0.01 || t > 6.0) break;\n" +
  "    }\n" +
  "    return clamp(r, 0.0, 1.0);\n" +
  "}\n" +
  "\n" +
  "float shade(vec3 p, vec3 n, vec3 rd, float id) {\n" +
  "    vec3 L = vec3(LX, LY, LZ);\n" +
  "    float dif = clamp(dot(n, L), 0.0, 1.0);\n" +
  "    float bac = clamp(dot(n, normalize(vec3(0.7, 0.2, 0.8))), 0.0, 1.0);\n" +
  "    float fre = pow(1.0 - clamp(dot(n, -rd), 0.0, 1.0), 3.0);\n" +
  "    float spe = pow(clamp(dot(n, normalize(L - rd)), 0.0, 1.0), 60.0);\n" +
  "    float alb = 0.8; float gloss = 0.8;\n" +
  "    if (id < 1.5) { vec2 m = p.xy * 3.0 + p.z * 2.0; alb = 0.95 - 0.25 * smoothstep(0.55, 0.8, 0.55 * vnoise(m) + 0.3 * vnoise(m * 2.1) + 0.15 * vnoise(m * 4.3)); }\n" +
  "    else if (id < 2.5) { alb = 0.34; gloss = 0.6; }\n" +
  "    else if (id < 3.75) { alb = id > 3.25 ? 0.88 : 0.16; gloss = 0.5; }\n" +
  "    else if (id < 4.5) { alb = 0.55; gloss = 1.8; }\n" +
  "    else { alb = id > 5.25 ? 0.12 : 0.95; gloss = 0.3; }\n" +
  "    float ao = clamp(map(p + n * 0.12).x / 0.12, 0.3, 1.0);\n" +
  "    return alb * (0.06 + 0.85 * dif + 0.2 * bac) * ao + gloss * spe + 0.3 * fre * ao;\n" +
  "}\n" +
  "\n" +
  "// Pass 1, at SCENE_RES: r = the lit surface, g = its coverage (the rest is the halftone, drawn in\n" +
  "// pass 2 at full resolution), b = 1 where the ray meets the floor plane.\n" +
  "vec4 effect(vec2 p) {\n" +
  "    vec2 uv = (p - 0.5 * box_size) / box_size.y; uv.y = -uv.y;\n" +
  "    vec3 ro = vec3(CX, CY, CZ);\n" +
  "    vec3 ww = normalize(vec3(0.4, 1.7, 0.0) - ro);\n" +
  "    vec3 uu = normalize(cross(vec3(0.0, 1.0, 0.0), ww));\n" +
  "    vec3 vv = cross(ww, uu);\n" +
  "    vec3 rd = normalize(uv.x * uu + uv.y * vv + 1.75 * ww);\n" +
  "    // One march for the camera ray and, off a white square, its reflection: one call site.\n" +
  "    vec4 board = vec4(0.0, 0.0, 0.0, 1.0);\n" +
  "    for (int bounce = 0; bounce < int(BOUNCES); bounce++) {\n" +
  "        // nothing lies past the board or beyond z = 5: rays stop there\n" +
  "        float tb = rd.y < 0.0 ? -ro.y / rd.y : -1.0;\n" +
  "        float id;\n" +
  "        float far = bounce == 0 ? (tb > 0.0 ? min(tb, 14.0) : 14.0) : 8.0;\n" +
  "        float t = march(ro, rd, far, bounce == 0 ? int(MARCH) : int(REFLECT), id);\n" +
  "        if (t > 0.0) {\n" +
  "            vec3 hit = ro + rd * t;\n" +
  "            float c = shade(hit, normalAt(hit), rd, id);\n" +
  "            // far pieces let the halftone through: a double exposure\n" +
  "            if (bounce == 0) return vec4(c, 1.0 - clamp((t - 9.0) * 0.15, 0.0, 0.4), 0.0, 1.0);\n" +
  "            board.r += 0.18 * c;\n" +
  "            break;\n" +
  "        }\n" +
  "        if (bounce > 0 || tb < 0.0) break;\n" +
  "        vec3 pos = ro + rd * tb;\n" +
  "        vec2 g = (pos.xz - vec2(0.45, 0.6)) / 0.62;\n" +
  "        float inside = step(abs(g.x), 6.0) * step(abs(g.y), 6.0);\n" +
  "        float chk = mod(floor(g.x) + floor(g.y), 2.0);\n" +
  "        vec2 fg = abs(fract(g) - 0.5);\n" +
  "        float seam = smoothstep(0.5, 0.485, max(fg.x, fg.y));\n" +
  "        float sq = mix(0.05, 0.8, chk) * mix(0.55, 1.0, seam);\n" +
  "        vec3 L = vec3(LX, LY, LZ);\n" +
  "        vec3 rr = reflect(rd, vec3(0.0, 1.0, 0.0));\n" +
  "        float sh = inside > 0.5 ? shadow(pos + vec3(0.0, 0.002, 0.0), L) : 1.0;\n" +
  "        float fade = exp(-0.11 * max(tb - 4.0, 0.0)) * smoothstep(-0.45, 0.25, -rd.y * 2.0 + 0.1);\n" +
  "        board = vec4(sq * (0.25 + 0.75 * sh) + 0.35 * pow(clamp(dot(rr, L), 0.0, 1.0), 40.0),\n" +
  "                     inside * fade * (1.0 - 0.25 * smoothstep(8.0, 14.0, tb)), 1.0, 1.0);\n" +
  "        // a glossy board: the pieces reflect in the white squares (the black ones hide it)\n" +
  "        if (chk < 0.5 || inside < 0.5) break;\n" +
  "        ro = pos + vec3(0.0, 0.01, 0.0);\n" +
  "        rd = rr;\n" +
  "    }\n" +
  "    return board;\n" +
  "}\n" +
  ""

const COMPOSITE : String =   "\n" +
  "float halftone(vec2 p, float t, float shock, vec2 shockAt) {\n" +
  "    float cell = max(7.0, box_size.y / 56.0);\n" +
  "    vec2 c = (floor(p / cell) + 0.5) * cell;\n" +
  "    vec2 u = c / box_size.y;\n" +
  "    float smoke = fbm(u * 2.6 + vec2(t * 0.025, -t * 0.018));\n" +
  "    float light = 0.3 + 1.0 * exp(-5.0 * dot(u - vec2(0.85, 0.02), u - vec2(0.85, 0.02)))\n" +
  "                + 0.7 * exp(-7.0 * dot(u - vec2(1.6, 0.3), u - vec2(1.6, 0.3)));\n" +
  "    float holes = 1.0 - 0.95 * exp(-30.0 * dot(u - vec2(0.24, 0.1), u - vec2(0.24, 0.1)))\n" +
  "                      - 0.9 * exp(-22.0 * dot(u - vec2(1.13, 0.34), u - vec2(1.13, 0.34)));\n" +
  "    float L = clamp(smoke * light * holes * 1.25, 0.0, 1.0);\n" +
  "    // the shock ring of a landing rolls out through the dots\n" +
  "    if (shock >= 0.0) {\n" +
  "        float dr = length(u - shockAt) - shock * 0.9;\n" +
  "        L += 0.6 * exp(-dr * dr * 400.0) * exp(-shock * 1.2);\n" +
  "    }\n" +
  "    // the dots fade in on first light, scattered\n" +
  "    L *= smoothstep(0.0, 1.0, t * 0.7 - hash(c) * 0.8);\n" +
  "    float rad = 0.5 * cell * sqrt(clamp(L, 0.0, 1.0));\n" +
  "    return smoothstep(rad + 0.8, rad - 0.8, length(p - c)) * (0.3 + 0.55 * L);\n" +
  "}\n" +
  "\n" +
  "float sparkle(vec2 p, float t) {\n" +
  "    float cell = box_size.y / 9.0;\n" +
  "    vec2 id = floor(p / cell);\n" +
  "    float h = hash(id + 3.1);\n" +
  "    if (h < 0.72) return 0.0;\n" +
  "    vec2 c = (id + vec2(hash(id + 7.0), hash(id + 1.3))) * cell;\n" +
  "    vec2 d = abs(p - c) / (box_size.y / 720.0);\n" +
  "    float tw = pow(0.5 + 0.5 * sin(t * (1.5 + 2.0 * h) + h * 40.0), 6.0);\n" +
  "    float star = exp(-length(d) * 0.35) + 0.6 * exp(-d.x * 0.9) * exp(-d.y * 0.04) + 0.6 * exp(-d.y * 0.9) * exp(-d.x * 0.04);\n" +
  "    return star * tw * 0.8;\n" +
  "}\n" +
  "\n" +
  "// Pass 2, at full resolution: the halftone smoke, the scene over it, sparkles and the grade.\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = T;\n" +
  "    vec2 uv = (p - 0.5 * box_size) / box_size.y; uv.y = -uv.y;\n" +
  "    vec2 n = input_size(0);\n" +
  "    float sc = max(box_size.x / n.x, box_size.y / n.y);\n" +
  "    vec4 s = input_raw(0, (p - 0.5 * box_size) / sc + 0.5 * n);\n" +
  "    float bg = 0.025 + 0.05 * (1.0 - length(uv)) + halftone(p, t, SHOCK, vec2(0.6, 0.62));\n" +
  "    bg *= 1.0 - 0.4 * s.b;\n" +
  "    float col = mix(bg, s.r, s.g);\n" +
  "    col += sparkle(p, t) * (0.55 + 0.45 * s.g);\n" +
  "    // grade: a soft shoulder, vignette, grain, first light, the flash of a landing queen\n" +
  "    col *= 1.0 - 0.55 * pow(length(uv * vec2(0.85, 1.1)), 2.2);\n" +
  "    col = col / (1.0 + 0.35 * col) * 1.3;\n" +
  "    col += (hash(p + fract(t * 13.0) * 91.7) - 0.5) * 0.06;\n" +
  "    col *= smoothstep(0.0, 2.2, t);\n" +
  "    col += 0.16 * FLASH;\n" +
  "    return vec4(vec3(clamp(col, 0.0, 1.0)), 1.0);\n" +
  "}\n" +
  ""
