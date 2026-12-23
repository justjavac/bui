import io, os, re, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
headers = [
    "third_party/bui/kit/include/BUI_kit.h",
    "third_party/bui/kit/include/BUI_anim.h",
    "third_party/bui/gpu/include/GPU_raster.h",
]

def strip_comments(s):
    s = re.sub(r"/\*.*?\*/", " ", s, flags=re.S)
    s = re.sub(r"//[^\n]*", " ", s)
    return s

structs = {}
for h in headers:
    s = strip_comments(io.open(ROOT + "/" + h, encoding="utf-8").read())
    i = 0
    while True:
        m = re.search(r"typedef\s+struct(?:\s+(\w+))?\s*\{", s[i:])
        if not m:
            break
        start = i + m.end()
        name = m.group(1)
        depth = 1
        j = start
        while j < len(s) and depth > 0:
            if s[j] == "{": depth += 1
            elif s[j] == "}": depth -= 1
            j += 1
        body = s[start:j-1]
        tail = re.match(r"\s*(\w+)\s*;", s[j:])
        tname = tail.group(1) if tail else name
        # fields split by ;
        fields = []
        for f in body.split(";"):
            f = " ".join(f.split())
            if f:
                fields.append(f)
        structs[tname] = fields
        i = j + (tail.end() if tail else 0)

# opaque typedefs
opaque = []
for h in headers:
    s = strip_comments(io.open(ROOT + "/" + h, encoding="utf-8").read())
    for m in re.finditer(r"typedef\s+struct\s+(\w+)\s+(\w+)\s*;", s):
        if m.group(1) == m.group(2):
            opaque.append(m.group(1))

os.makedirs(os.path.join(ROOT, "_analysis"), exist_ok=True)
with io.open(os.path.join(ROOT, "_analysis", "typedefs.txt"), "w", encoding="utf-8") as f:
    f.write("OPAQUE: " + ", ".join(sorted(set(opaque))) + "\n\n")
    for k in sorted(structs):
        f.write(f"typedef struct {k} {{\n")
        for fl in structs[k]:
            f.write(f"    {fl};\n")
        f.write("};\n\n")
json.dump(structs, io.open(ROOT + "/_analysis/structs.json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print("struct count", len(structs), "opaque", len(set(opaque)))
