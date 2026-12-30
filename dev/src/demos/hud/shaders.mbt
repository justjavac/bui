// Machine-extracted string constants (verbatim bytes from upstream demo; CSS excluded).

const SCREEN : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float g = U[1];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    // a launch tears the screen: slices jump sideways, easing out over a quarter second\n" +
  "    vec3 y = vec3(0.95, 0.9, 0.0);\n" +
  "    vec3 c = vec3(0.0);\n" +
  "    if (g >= 0.0 && g < 0.25) {\n" +
  "        float k = 1.0 - g / 0.25;\n" +
  "        float r = hash(vec2(floor(uv.y * 40.0), floor(t * 30.0)));\n" +
  "        p.x += step(0.7, r) * (r - 0.7) * 120.0 * k * k;\n" +
  "        // torn slices light up, yellow and cyan\n" +
  "        c += mix(y, vec3(0.25, 0.9, 1.0), fract(r * 7.0)) * 0.35 * step(0.86, r) * k;\n" +
  "    }\n" +
  "    // a warm haze in the middle, falling off to the corners\n" +
  "    c += y * 0.05 * (1.0 - smoothstep(0.1, 0.8, length((uv - 0.5) * vec2(1.6, 1.0))));\n" +
  "    // dot grid\n" +
  "    vec2 d = mod(p, 32.0) - 16.0;\n" +
  "    c += y * 0.2 * smoothstep(1.6, 0.6, length(d));\n" +
  "    // a slow bright band rolling down, and the scanlines\n" +
  "    float roll = fract(t * 0.07);\n" +
  "    c += vec3(0.2, 0.9, 1.0) * 0.05 * smoothstep(0.06, 0.0, abs(1.0 - uv.y - roll));\n" +
  "    c *= 0.8 + 0.2 * sin(p.y * 3.14159);\n" +
  "    if (g >= 0.0 && g < 0.06) c += vec3(0.25, 0.9, 1.0) * 0.12;\n" +
  "    c += (hash(p + fract(t) * 91.0) - 0.5) * 0.035;\n" +
  "    return vec4(max(c, 0.0), 1.0);\n" +
  "}\n" +
  ""

const MINIMAP : String =   "\n" +
  "float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }\n" +
  "\n" +
  "vec4 effect(vec2 p) {\n" +
  "    float t = U[0]; float secure = U[1];\n" +
  "    vec2 uv = p / box_size;\n" +
  "    vec2 q = (uv - vec2(0.55, 0.45)) * vec2(box_size.x / box_size.y, 1.0);\n" +
  "    vec3 y = vec3(0.95, 0.9, 0.0);\n" +
  "    vec3 cy = vec3(0.25, 0.75, 1.0);\n" +
  "    vec3 c = vec3(0.0);\n" +
  "    // city blocks, turned 35 degrees, drifting as you walk\n" +
  "    float ca = 0.82; float sa = 0.572;\n" +
  "    vec2 w = q + vec2(0.0, t * 0.012);\n" +
  "    vec2 m = vec2(ca * w.x - sa * w.y, sa * w.x + ca * w.y) * 4.2;\n" +
  "    vec2 id = floor(m); vec2 f = fract(m) - 0.5;\n" +
  "    float h = hash(id);\n" +
  "    vec2 sz = vec2(0.30 + 0.12 * h, 0.27 + 0.16 * hash(id + 3.1));\n" +
  "    float dd = max(abs(f.x) - sz.x, abs(f.y) - sz.y);\n" +
  "    float on = step(0.22, h);\n" +
  "    c += y * on * (0.07 * step(dd, 0.0) + 0.5 * smoothstep(0.018, 0.0, abs(dd)));\n" +
  "    // parking stripes in some blocks\n" +
  "    c += y * 0.25 * on * step(0.75, h) * step(dd, -0.05) * step(0.8, fract(f.x * 9.0));\n" +
  "    // range rings and the sweep\n" +
  "    float r = length(q);\n" +
  "    c += y * 0.12 * smoothstep(0.006, 0.0, abs(fract(r * 3.2) - 0.5) - 0.49);\n" +
  "    float ang = atan2(q.x, q.y) / 6.2831853 + 0.5;\n" +
  "    float sweep = fract(ang - t * 0.3);\n" +
  "    c += mix(y, cy, secure) * pow(1.0 - sweep, 8.0) * 0.32;\n" +
  "    // blips: a few blocks light as the sweep passes\n" +
  "    vec2 bid = floor(q * 6.0);\n" +
  "    float bl = step(0.93, hash(bid + 17.0)) * smoothstep(0.12, 0.0, length(fract(q * 6.0) - 0.5));\n" +
  "    float since = fract(atan2(bid.x + 0.5, bid.y + 0.5) / 6.2831853 + 0.5 - t * 0.3);\n" +
  "    c += vec3(1.0, 0.35, 0.3) * bl * pow(1.0 - since, 3.0) * 1.4;\n" +
  "    // you: a cone of view and a triangle\n" +
  "    vec2 o = q - vec2(-0.02, 0.06);\n" +
  "    float view = atan2(o.x, o.y);\n" +
  "    float cone = smoothstep(0.5, 0.0, abs(view + 0.9)) * smoothstep(0.32, 0.0, length(o));\n" +
  "    c += cy * cone * 0.45;\n" +
  "    vec2 tq = o * 22.0;\n" +
  "    float tri = max(abs(tq.x) * 0.866 + tq.y * 0.5, -tq.y) - 0.5;\n" +
  "    c = mix(c, cy, smoothstep(0.08, 0.0, abs(tri)) * 0.9);\n" +
  "    // the noise you are making: rings off a point to the west\n" +
  "    vec2 s = q - vec2(-0.33, 0.12);\n" +
  "    c += y * smoothstep(0.03, 0.0, length(s));\n" +
  "    float ring = fract(length(s) * 7.0 - t * 1.2);\n" +
  "    c += y * 0.4 * smoothstep(0.1, 0.0, abs(ring - 0.5) - 0.4) * smoothstep(0.2, 0.0, length(s)) * step(0.0, s.x);\n" +
  "    c *= 0.85 + 0.15 * sin(p.y * 3.14159);\n" +
  "    return vec4(c, 1.0);\n" +
  "}\n" +
  ""
