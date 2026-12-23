// Pure in-memory virtual file system: paths, seed data, sandbox guard and
// undoable operations. Zero disk IO, zero FFI, deterministic.

const SANDBOX : String = "C:/bui_files_demo"
const HOME_DIR : String = "C:/Users/Artist"
const TEMP_DIR : String = "C:/Temp"
const DRIVE_C : String = "C:"
const DRIVE_D : String = "D:"

#derive(Eq)
priv struct VEntry {
  name : String
  path : String
  dir : Bool
  size : Int
  modified : Int
  content : String
  thumb_kind : Int
  thumb_seed : Int
}

#derive(Eq)
priv enum Op {
  OpRename(String, String)
  OpMkdir(String)
  OpTrash(String, String)
  OpMove(String, String)
  OpMade(String)
}

#derive(Eq)
priv struct Step {
  what : String
  ops : Array[Op]
  undone : Bool
}

fn ventry_hidden(e : VEntry) -> Bool {
  e.name.has_prefix(".")
}

fn ventry_ext(e : VEntry) -> String {
  if e.dir {
    return ""
  }
  let cs = e.name.to_array()
  let mut dot = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '.' {
      dot = i
    }
  }
  if dot > 0 && dot < cs.length() - 1 {
    lower_ascii(chars_sub(cs, dot + 1, cs.length()))
  } else {
    ""
  }
}

fn ventry_kind(e : VEntry) -> String {
  if e.dir {
    return "folder"
  }
  let ext = ventry_ext(e)
  match ext {
    "png" | "jpg" | "jpeg" | "webp" | "gif" | "bmp" | "tga" | "tif" | "tiff" | "hdr" | "exr" | "svg" => "image"
    "txt" | "md" | "rs" | "py" | "toml" | "json" | "cfg" | "ini" | "log" | "c" | "h" | "js" | "ts" | "html" | "css" => "text"
    "csv" | "tsv" => "data"
    "blend" | "blend1" => "blend"
    "wav" | "mp3" | "flac" | "ogg" | "m4a" => "audio"
    "zip" | "7z" | "tar" | "gz" | "rar" => "archive"
    _ => "file"
  }
}

fn ventry_is_image(e : VEntry) -> Bool {
  ventry_kind(e) == "image" && ventry_ext(e) != "exr"
}

fn ventry_type_label(e : VEntry) -> String {
  if e.dir {
    "Folder"
  } else {
    let ext = ventry_ext(e)
    if ext.is_empty() {
      "File"
    } else {
      upper_ascii(ext) + " file"
    }
  }
}

fn is_alpha_char(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

fn vfs_normalize(p : String) -> String {
  let t = p.trim().to_owned()
  let raw = StringBuilder()
  for c in t {
    raw.write_char(if c == '\\' { '/' } else { c })
  }
  let cs = raw.to_string().to_array()
  let mut prefix = ""
  let mut body_start = 0
  if cs.length() >= 2 && is_alpha_char(cs[0]) && cs[1] == ':' {
    prefix = cs[0].to_ascii_uppercase().to_string() + ":"
    body_start = 2
  } else if cs.length() > 0 && cs[0] == '/' {
    prefix = "/"
    body_start = 1
  }
  let segs : Array[String] = []
  let mut cur = body_start
  for i = body_start; i <= cs.length(); i = i + 1 {
    if i == cs.length() || cs[i] == '/' {
      if i > cur {
        let seg = chars_sub(cs, cur, i)
        if seg == "." {
          ()
        } else if seg == ".." {
          if segs.length() > 0 && segs[segs.length() - 1] != ".." {
            let _ = segs.pop()
          } else if prefix.is_empty() {
            segs.push(seg)
          }
        } else {
          segs.push(seg)
        }
      }
      cur = i + 1
    }
  }
  let sb = StringBuilder()
  for k = 0; k < segs.length(); k = k + 1 {
    if k > 0 {
      sb.write_char('/')
    }
    sb.write_string(segs[k])
  }
  let body = sb.to_string()
  if prefix.is_empty() {
    body
  } else if prefix.has_suffix("/") {
    prefix + body
  } else if body.is_empty() {
    prefix
  } else {
    prefix + "/" + body
  }
}

fn vfs_join(base : String, name : String) -> String {
  if name.has_prefix("/") || (name.length() >= 2 && name.to_array()[1] == ':') {
    return vfs_normalize(name)
  }
  if base.is_empty() {
    vfs_normalize(name)
  } else if base.has_suffix("/") {
    vfs_normalize(base + name)
  } else {
    vfs_normalize(base + "/" + name)
  }
}

fn vfs_parent(p : String) -> String? {
  let n = vfs_normalize(p)
  let cs = n.to_array()
  let mut slash = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '/' {
      slash = i
    }
  }
  if slash < 0 {
    None
  } else if slash == 0 {
    Some("/")
  } else {
    Some(chars_sub(cs, 0, slash))
  }
}

fn vfs_name(p : String) -> String {
  let n = vfs_normalize(p)
  let cs = n.to_array()
  let mut slash = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '/' {
      slash = i
    }
  }
  if slash >= 0 && slash + 1 < cs.length() {
    chars_sub(cs, slash + 1, cs.length())
  } else {
    n
  }
}

fn vfs_split_stem_ext(name : String) -> (String, String) {
  let cs = name.to_array()
  let mut dot = -1
  for i = 0; i < cs.length(); i = i + 1 {
    if cs[i] == '.' {
      dot = i
    }
  }
  if dot > 0 {
    (chars_sub(cs, 0, dot), chars_sub(cs, dot, cs.length()))
  } else {
    (name, "")
  }
}

fn vfs_strict_child(p : String, dir : String) -> Bool {
  let n = vfs_normalize(p)
  let d = vfs_normalize(dir)
  let sep = if d == "/" { "/" } else { d + "/" }
  n != d && n.has_prefix(sep)
}

fn vfs_inside_or_self(p : String, dir : String) -> Bool {
  vfs_normalize(p) == vfs_normalize(dir) || vfs_strict_child(p, dir)
}

/// Strictly inside the sandbox (never the sandbox root itself).
fn vfs_writable(p : String) -> Bool {
  vfs_strict_child(vfs_normalize(p), SANDBOX)
}

fn vfs_is_root(p : String) -> Bool {
  vfs_normalize(p) == SANDBOX
}

fn vfs_here_writable(dir : String) -> Bool {
  vfs_inside_or_self(dir, SANDBOX)
}

// ---- lookup ----------------------------------------------------------------

fn vfs_find(vfs : Array[VEntry], path : String) -> VEntry? {
  let n = vfs_normalize(path)
  for e in vfs {
    if e.path == n {
      return Some(e)
    }
  }
  None
}

fn vfs_exists(vfs : Array[VEntry], path : String) -> Bool {
  vfs_find(vfs, path) is Some(_)
}

fn vfs_is_dir(vfs : Array[VEntry], path : String) -> Bool {
  let n = vfs_normalize(path)
  if n == DRIVE_C || n == DRIVE_D || n == "/" {
    return true
  }
  match vfs_find(vfs, n) {
    Some(e) => e.dir
    None => false
  }
}

fn vfs_children(vfs : Array[VEntry], dir : String) -> Array[VEntry] {
  let d = vfs_normalize(dir)
  let out : Array[VEntry] = []
  for e in vfs {
    if vfs_parent(e.path) == Some(d) {
      out.push(e)
    }
  }
  out.sort_by(fn(a, b) { @demos.str_cmp(lower_ascii(a.name), lower_ascii(b.name)) })
  out
}

fn vfs_tree_children(vfs : Array[VEntry], dir : String, show_hidden : Bool) -> Array[VEntry] {
  let all = vfs_children(vfs, dir)
  let out : Array[VEntry] = []
  for e in all {
    if e.dir && (show_hidden || !ventry_hidden(e)) {
      out.push(e)
    }
  }
  out.sort_by(fn(a, b) { @demos.str_cmp(lower_ascii(a.name), lower_ascii(b.name)) })
  out
}

fn cs_len_of(s : String) -> Int {
  s.to_array().length()
}

fn str_arr_has(arr : Array[String], s : String) -> Bool {
  for x in arr {
    if x == s {
      return true
    }
  }
  false
}

fn str_arr_add_sorted(arr : Array[String], s : String) -> Array[String] {
  if str_arr_has(arr, s) {
    return arr
  }
  let out = arr.copy()
  out.push(s)
  out.sort_by(fn(a, b) { @demos.str_cmp(a, b) })
  out
}

fn str_arr_remove(arr : Array[String], s : String) -> Array[String] {
  let out : Array[String] = []
  for x in arr {
    if x != s {
      out.push(x)
    }
  }
  out
}

fn str_arr_sorted_unique(arr : Array[String]) -> Array[String] {
  let out : Array[String] = []
  for x in arr {
    if !str_arr_has(out, x) {
      out.push(x)
    }
  }
  out.sort_by(fn(a, b) { @demos.str_cmp(a, b) })
  out
}

// ---- seed ------------------------------------------------------------------

fn seed_dir(out : Array[VEntry], path : String, mtime : Int) -> Unit {
  out.push({
    name: vfs_name(path),
    path: vfs_normalize(path),
    dir: true,
    size: 0,
    modified: mtime,
    content: "",
    thumb_kind: -1,
    thumb_seed: 0,
  })
}

fn seed_file(
  out : Array[VEntry],
  path : String,
  size : Int,
  content : String,
  mtime : Int,
  tk : Int,
  ts : Int,
) -> Unit {
  out.push({
    name: vfs_name(path),
    path: vfs_normalize(path),
    dir: false,
    size,
    modified: mtime,
    content,
    thumb_kind: tk,
    thumb_seed: ts,
  })
}

/// Full deterministic virtual filesystem: the sandbox plus read-only virtual
/// Home, Temp and drive locations (never the real disk).
fn init_vfs() -> Array[VEntry] {
  let out : Array[VEntry] = []
  seed_dir(out, SANDBOX, BASE_EPOCH - 30 * 86400)
  let dirs = [
    "Projects", "Projects/Spaceship", "Projects/Spaceship/renders",
    "Projects/Lighthouse", "Textures", "Documents", "Audio", ".trash",
  ]
  for i = 0; i < dirs.length(); i = i + 1 {
    seed_dir(out, vfs_join(SANDBOX, dirs[i]), BASE_EPOCH - (i + 1) * 20 * 3600)
  }
  let texts = [
    ("Documents/readme.txt", "This is the BUI Files sandbox.\n\nEverything here may be renamed, moved, copied or deleted:\nthe app writes nowhere else.\n"),
    ("Documents/todo.md", "# To do\n\n- [x] model the hull\n- [ ] UV the wings\n- [ ] bake the AO\n- [ ] render the turntable\n"),
    ("Documents/budget.csv", "item,cost\nrender farm,120\nHDRIs,35\ncoffee,48\n"),
    ("Projects/Spaceship/notes.md", "Spaceship\n=========\n\nScale: 1 unit = 1 m. Cycles, 256 samples, denoised.\n"),
    ("Projects/Lighthouse/scene.txt", "camera 35mm, f/2.8\nsun 4.5 W/m², 32° elevation\n"),
    (".hidden_settings", "theme = dark\n"),
  ]
  for i = 0; i < texts.length(); i = i + 1 {
    let (rel, txt) = texts[i]
    seed_file(out, vfs_join(SANDBOX, rel), utf8_len(txt), txt, BASE_EPOCH - (i + 2) * 3600 * 7, -1, 0)
  }
  let blend1 = "BLENDER-v400 (a placeholder, not a real .blend)"
  let blend2 = "BLENDER-v400 (a placeholder)"
  seed_file(out, vfs_join(SANDBOX, "Projects/Spaceship/spaceship.blend"), utf8_len(blend1), blend1, BASE_EPOCH - 2 * 86400 - 3600, -1, 0)
  seed_file(out, vfs_join(SANDBOX, "Projects/Lighthouse/lighthouse.blend"), utf8_len(blend2), blend2, BASE_EPOCH - 3 * 86400 - 7200, -1, 0)
  seed_file(out, vfs_join(SANDBOX, "Audio/hum.wav"), 12, "", BASE_EPOCH - 5 * 86400, -1, 0)
  seed_file(out, vfs_join(SANDBOX, "Textures/textures.zip"), 4096, "", BASE_EPOCH - 4 * 86400, -1, 0)
  seed_file(out, vfs_join(SANDBOX, "Projects/Spaceship/renders/cache.bin"), 6 * 1024 * 1024, "", BASE_EPOCH - 90 * 60, -1, 0)
  let tex = [("bricks.png", 0), ("checker.png", 1), ("noise.png", 2), ("gradient.png", 3)]
  let tex_sizes = [5120, 1280, 18432, 3072]
  for k = 0; k < tex.length(); k = k + 1 {
    let (name, kind) = tex[k]
    seed_file(out, vfs_join(SANDBOX, "Textures/" + name), tex_sizes[k], "", BASE_EPOCH - (k + 1) * 5400, kind, 1)
  }
  for k = 1; k <= 4; k = k + 1 {
    seed_file(
      out,
      vfs_join(SANDBOX, "Projects/Spaceship/renders/frame_" + pad_int(k, 4) + ".png"),
      24576 + k * 512,
      "",
      BASE_EPOCH - (10 - k) * 1800,
      4,
      k,
    )
  }

  // Read-only virtual locations outside the sandbox.
  seed_dir(out, DRIVE_C + "/Users", BASE_EPOCH - 90 * 86400)
  seed_dir(out, TEMP_DIR, BASE_EPOCH - 2 * 86400)
  seed_dir(out, HOME_DIR, BASE_EPOCH - 60 * 86400)
  let home_subs = ["Desktop", "Documents", "Downloads", "Pictures", "Music", "Videos"]
  for i = 0; i < home_subs.length(); i = i + 1 {
    seed_dir(out, vfs_join(HOME_DIR, home_subs[i]), BASE_EPOCH - (i + 10) * 86400)
  }
  let home_texts = [
    ("welcome.txt", "Welcome to your virtual Home folder.\nPlaces outside the Sandbox are read-only.\n"),
    ("Desktop/notes.txt", "Render notes:\n- check lighting\n- pack textures\n"),
    ("Desktop/todo.txt", "Call the client at 14:00\n"),
    ("Documents/letter.txt", "Dear team,\n\nThe Spaceship model is ready for review.\n"),
    ("Documents/plan.md", "# Plan\n\n1. Blockout\n2. Detail\n3. Render\n"),
    ("Documents/invoices.csv", "invoice,amount\n001,350\n002,480\n"),
    ("Videos/render_notes.txt", "Turntable frames are exported into the Sandbox.\n"),
  ]
  for i = 0; i < home_texts.length(); i = i + 1 {
    let (rel, txt) = home_texts[i]
    seed_file(out, vfs_join(HOME_DIR, rel), utf8_len(txt), txt, BASE_EPOCH - (i + 3) * 11 * 3600, -1, 0)
  }
  seed_file(out, vfs_join(HOME_DIR, "Desktop/wallpaper.png"), 6120, "", BASE_EPOCH - 7 * 86400, 3, 2)
  seed_file(out, vfs_join(HOME_DIR, "Downloads/installer.exe"), 524288, "", BASE_EPOCH - 9 * 86400, -1, 0)
  seed_file(out, vfs_join(HOME_DIR, "Downloads/archive.zip"), 8192, "", BASE_EPOCH - 8 * 86400, -1, 0)
  seed_file(out, vfs_join(HOME_DIR, "Pictures/sunset.png"), 4210, "", BASE_EPOCH - 12 * 86400, 3, 4)
  seed_file(out, vfs_join(HOME_DIR, "Pictures/studio.png"), 22300, "", BASE_EPOCH - 13 * 86400, 4, 6)
  seed_file(out, vfs_join(HOME_DIR, "Music/hum_loop.wav"), 176400, "", BASE_EPOCH - 15 * 86400, -1, 0)

  // Temp contents.
  seed_dir(out, TEMP_DIR + "/bui_cache", BASE_EPOCH - 6 * 3600)
  seed_file(out, TEMP_DIR + "/bui_cache/shader.cache", 65536, "", BASE_EPOCH - 6 * 3600, -1, 0)
  seed_file(out, TEMP_DIR + "/session.log", 412, "BUI session started\nLoading kit theme\nReady.\n", BASE_EPOCH - 1800, -1, 0)
  seed_file(out, TEMP_DIR + "/scratch.txt", 25, "Temporary scratch notes.\n", BASE_EPOCH - 2400, -1, 0)
  seed_file(out, TEMP_DIR + "/dump.bin", 32768, "", BASE_EPOCH - 5400, -1, 0)
  seed_file(out, TEMP_DIR + "/archive.tmp", 1024, "", BASE_EPOCH - 7200, -1, 0)

  // D: drive virtual assets.
  seed_dir(out, DRIVE_D + "/Assets", BASE_EPOCH - 20 * 86400)
  seed_file(out, DRIVE_D + "/Assets/hdri_studio.png", 9130, "", BASE_EPOCH - 18 * 86400, 3, 8)
  seed_file(out, DRIVE_D + "/Assets/lighthouse_mesh.blend", utf8_len(blend2), blend2, BASE_EPOCH - 17 * 86400, -1, 0)
  seed_file(out, DRIVE_D + "/Assets/readme.txt", 36, "Shared virtual D: assets (read-only).\n", BASE_EPOCH - 16 * 86400, -1, 0)
  out
}

fn places_list() -> Array[(String, String)] {
  [
    ("Sandbox", SANDBOX),
    ("Home", HOME_DIR),
    ("Desktop", vfs_join(HOME_DIR, "Desktop")),
    ("Documents", vfs_join(HOME_DIR, "Documents")),
    ("Downloads", vfs_join(HOME_DIR, "Downloads")),
    ("Pictures", vfs_join(HOME_DIR, "Pictures")),
    ("Music", vfs_join(HOME_DIR, "Music")),
    ("Videos", vfs_join(HOME_DIR, "Videos")),
    ("Temp", TEMP_DIR),
    ("Drive C:", DRIVE_C),
    ("Drive D:", DRIVE_D),
  ]
}

// ---- trash slots, apply, inverse -------------------------------------------

/// Deterministic `.trash` slot for `p`; returns `(slot_path, next_seq)`.
fn make_trash_slot(vfs : Array[VEntry], seq : Int, p : String) -> (String, Int) {
  let trash = vfs_join(SANDBOX, ".trash")
  let mut n = seq
  let mut candidate = vfs_join(trash, pad_int(n, 6) + "_" + vfs_name(p))
  while vfs_exists(vfs, candidate) {
    n += 1
    candidate = vfs_join(trash, pad_int(n, 6) + "_" + vfs_name(p))
  }
  (candidate, n + 1)
}

/// Applies one op purely. On refusal or conflict returns `(vfs, err)` with
/// `err` non-empty and `vfs` untouched.
fn vfs_apply_op(vfs : Array[VEntry], op : Op) -> (Array[VEntry], String) {
  match op {
    OpRename(from0, to0) | OpMove(from0, to0) | OpTrash(from0, to0) => {
      let from = vfs_normalize(from0)
      let to = vfs_normalize(to0)
      if !vfs_writable(from) || !vfs_writable(to) {
        return (vfs, "outside the sandbox")
      }
      if vfs_exists(vfs, to) {
        return (vfs, vfs_name(to) + " exists")
      }
      if vfs_strict_child(to, from) {
        return (vfs, "cannot move a folder into itself")
      }
      let parent = vfs_parent(to)
      match parent {
        Some(pd) =>
          if !vfs_is_dir(vfs, pd) {
            return (vfs, "No such folder: " + pd)
          }
        None => return (vfs, "No such folder")
      }
      if !vfs_exists(vfs, from) {
        return (vfs, vfs_name(from) + " does not exist")
      }
      let out = vfs.copy()
      let prefix = from + "/"
      for i = 0; i < out.length(); i = i + 1 {
        let e = out[i]
        if e.path == from {
          out[i] = { ..e, path: to, name: vfs_name(to) }
        } else if e.path.has_prefix(prefix) {
          let ecs = e.path.to_array()
          let suffix = chars_sub(ecs, cs_len_of(prefix), ecs.length())
          out[i] = { ..e, path: to + "/" + suffix }
        }
      }
      (out, "")
    }
    OpMkdir(p0) => {
      let p = vfs_normalize(p0)
      if !vfs_writable(p) {
        return (vfs, "outside the sandbox")
      }
      if vfs_exists(vfs, p) {
        return (vfs, vfs_name(p) + " exists")
      }
      match vfs_parent(p) {
        Some(pd) =>
          if !vfs_is_dir(vfs, pd) {
            return (vfs, "No such folder: " + pd)
          }
        None => return (vfs, "No such folder")
      }
      let out = vfs.copy()
      seed_dir(out, p, BASE_EPOCH)
      (out, "")
    }
    OpMade(_) => (vfs, "")
  }
}

/// Inverse op (upstream `Files::inverse`), allocating deterministic trash
/// slots for `Mkdir` / `Made`.
fn inverse_op(vfs : Array[VEntry], seq : Int, op : Op) -> (Op, Int) {
  match op {
    OpRename(from, to) | OpMove(from, to) | OpTrash(from, to) => (swap_move_op(op, from, to), seq)
    OpMkdir(p) | OpMade(p) => {
      let (slot, next_seq) = make_trash_slot(vfs, seq, p)
      (Op::OpTrash(p, slot), next_seq)
    }
  }
}

fn swap_move_op(op : Op, from : String, to : String) -> Op {
  match op {
    OpRename(_, _) => Op::OpRename(to, from)
    OpMove(_, _) => Op::OpMove(to, from)
    _ => Op::OpTrash(to, from)
  }
}

// ---- copy planning ----------------------------------------------------------

#derive(Eq)
priv struct CopyItem {
  src : String
  dst : String
  size : Int
  name : String
  content : String
  thumb_kind : Int
  thumb_seed : Int
  modified : Int
}

priv struct CopyPlan {
  dirs : Array[(String, Int)]
  files : Array[CopyItem]
  made : Array[String]
}

fn empty_copy_plan() -> CopyPlan {
  { dirs: [], files: [], made: [] }
}

fn collect_copy(vfs : Array[VEntry], from : String, to : String, plan : CopyPlan) -> CopyPlan {
  let dirs = plan.dirs.copy()
  let files = plan.files.copy()
  let made = plan.made.copy()
  match vfs_find(vfs, from) {
    Some(e) =>
      if e.dir {
        dirs.push((to, e.modified))
        made.push(to)
        let kids = vfs_children(vfs, from)
        let mut p = { dirs, files, made }
        for k in kids {
          p = collect_copy(vfs, k.path, vfs_join(to, k.name), p)
        }
        p
      } else {
        files.push({
          src: from,
          dst: to,
          size: e.size,
          name: vfs_name(to),
          content: e.content,
          thumb_kind: e.thumb_kind,
          thumb_seed: e.thumb_seed,
          modified: e.modified,
        })
        made.push(to)
        { dirs, files, made }
      }
    None => { dirs, files, made }
  }
}

fn copy_item_entry(ci : CopyItem, size_override : Int) -> VEntry {
  {
    name: ci.name,
    path: ci.dst,
    dir: false,
    size: size_override,
    modified: ci.modified,
    content: ci.content,
    thumb_kind: ci.thumb_kind,
    thumb_seed: ci.thumb_seed,
  }
}
