// `@ui`: incremental values (`Val`), state helpers, the runtime, and `App`.

///|
/// A lazily evaluated, pull-based value with optional memoization in combinators.
///
/// Nothing runs until `evaluate()` is called (directly or by a downstream
/// combinator). `constant` returns its captured value as-is; `map` (and the
/// generated `map2`..`map9` / `view`..`view9`) memoize on their last input(s)
/// using `Eq`; `create_state*` values read the cell's current model on each
/// read; `switch`/`enumerate` and `assoc`/`assoc_by` return unmemoized outer
/// wrappers that run their per-read logic on every `evaluate()`.
///
/// Example:
/// ```mbt nocheck
/// let count = Val::constant(2)
/// let doubled = count.map(fn(n : Int) -> Int { n * 2 })
/// let result = doubled.evaluate()
/// assert_eq(result, 4)
/// ```
pub(all) struct Val[A] {
  /// Lazy evaluation function invoked by `Val::evaluate`. Called on every
  /// `evaluate()` of this `Val`; combinators wrap it with their own logic.
  eval : () -> A
}

///|
/// Creates an unmemoized `Val[A]` from a lazy evaluation function `f`.
///
/// Each `evaluate()` on the returned `Val` calls `f()` directly and returns its
/// result; `val_new` itself keeps no cache. Chain `.map` or `.view` on top of a
/// `val_new` value to memoize derived outputs by input equality. `{ eval: f }`
/// constructs the identical value.
///
/// Example:
/// ```mbt nocheck
/// let calls = Ref(0)
/// let v = val_new(fn() -> Int {
///   calls.val = calls.val + 1
///   calls.val * 10
/// })
/// assert_eq(v.evaluate(), 10)
/// assert_eq(v.evaluate(), 20)
/// ```
pub fn[A] val_new(f : () -> A) -> Val[A] {
  { eval: f, }
}

///|
/// Evaluates the value now: calls `self.eval()` immediately and returns its
/// result.
///
/// This is the pull point of the value graph. For memoized combinators such as
/// `map`, `self.eval()` evaluates its upstream `Val` and then returns either the
/// cached output or a freshly computed one; for `val_new` or `switch` wrappers
/// it runs their closure directly on every call.
///
/// Example:
/// ```mbt nocheck
/// let base = val_new(fn() -> Int { 21 })
/// let answer = base.map(fn(x : Int) -> Int { x * 2 }).evaluate()
/// assert_eq(answer, 42)
/// ```
pub fn[A] Val::evaluate(self : Val[A]) -> A {
  (self.eval)()
}

///|
/// Returns a `Val[A]` that always evaluates to `v`.
///
/// `v` is captured once at construction and returned by every `evaluate()`
/// without invoking any user function or re-reading mutable state.
pub fn[A] Val::constant(v : A) -> Val[A] {
  let cache = v
  val_new(fn() { cache })
}

///|
/// Memoized transform: `f` only runs when the evaluated input changes (`A : Eq`;
/// `B` needs no `Eq`).
///
/// On each `evaluate()` the wrapper evaluates `self` to `x` first. If this
/// returned `Val` already produced an output for an `==` equal input, it returns
/// that cached output without calling `f`. Only the single most recent input
/// and output are remembered: alternating inputs such as `1 -> 2 -> 1` re-run
/// `f` on each change. The memo slot lives in the returned `Val` instance and is
/// shared by all readers of that instance (not shared across separate `map`
/// calls).
///
/// Example:
/// ```mbt nocheck
/// let calls = Ref(0)
/// let n = Val::constant(3)
/// let label = n.map(fn(x : Int) -> String {
///   calls.val = calls.val + 1
///   "n=" + x.to_string()
/// })
/// assert_eq(label.evaluate(), "n=3")
/// assert_eq(label.evaluate(), "n=3")
/// assert_eq(calls.val, 1)
/// ```
pub fn[A : Eq, B] Val::map(self : Val[A], f : (A) -> B) -> Val[B] {
  let last : Ref[A?] = Ref(None)
  let cache : Ref[B?] = Ref(None)
  val_new(fn() {
    let x = self.evaluate()
    match (last.val, cache.val) {
      (Some(prev), Some(cached)) if prev == x => cached
      _ => {
        let y = f(x)
        last.val = Some(x)
        cache.val = Some(y)
        y
      }
    }
  })
}

///|
/// Dynamically selects a branch `Val` and evaluates it on every read.
///
/// Each `evaluate()` runs `f(self.evaluate()).evaluate()` immediately: it reads
/// `self`, calls `f` to obtain the current branch `Val[C]`, and evaluates that
/// branch. The selected branch `Val` is not cached or reused across reads, and
/// `f` is called again on every read even when `self` has not changed.
///
/// Compatibility bounds: `E : Enumerate + Eq` and `C : Eq` are required by the
/// signature for Rabbita API parity, but the implementation itself uses neither
/// `==` nor `Enumerate::tag` (nor is `tag` stored on the result for downstream
/// reconciliation here). Prefer placing `map`/`view` on stable upstream `Val`s
/// rather than relying on memo caches built fresh inside `f`.
///
/// Example:
/// ```mbt nocheck
/// let st : Ref[Status[Int]] = Ref(Pending)
/// let src = val_new(fn() -> Status[Int] { st.val })
/// let label = src.switch(fn(s : Status[Int]) -> Val[String] {
///   match s {
///     Pending => Val::constant("loading")
///     Loaded(n) => Val::constant("ok:" + n.to_string())
///     Failed(_) => Val::constant("error")
///   }
/// })
/// assert_eq(label.evaluate(), "loading")
/// st.val = Loaded(7)
/// assert_eq(label.evaluate(), "ok:7")
/// ```
pub fn[E : @common.Enumerate + Eq, C : Eq] Val::switch(
  self : Val[E],
  f : (E) -> Val[C],
) -> Val[C] {
  val_new(fn() { f(self.evaluate()).evaluate() })
}

///|
/// Like `switch`, keyed by `by~` in the signature only (kept for API
/// compatibility).
///
/// `by` is accepted but never called (discarded via `let _ = by`). Evaluation
/// is `f(self.evaluate()).evaluate()` on every `evaluate()` with no branch
/// caching. The signature requires `E : Eq` (no `Enumerate` bound); like
/// `switch`, `==` and `C : Eq` are not used by the body.
///
/// Example:
/// ```mbt nocheck
/// let mode = Val::constant(2)
/// let tens = mode.switch_by(
///   fn(e : Int) -> Val[Int] { Val::constant(e * 10) },
///   by=fn(e : Int) -> String { "mode-" + e.to_string() },
/// )
/// assert_eq(tens.evaluate(), 20)
/// ```
pub fn[E : Eq, C : Eq] Val::switch_by(
  self : Val[E],
  f : (E) -> Val[C],
  by~ : (E) -> String,
) -> Val[C] {
  let _ = by
  val_new(fn() { f(self.evaluate()).evaluate() })
}

///|
/// Equivalent to `Val::switch`: delegates directly to `self.switch(f)`.
///
/// On every read it evaluates `f(self.evaluate()).evaluate()` without branch
/// caching. Keeps the `E : Enumerate + Eq` and `C : Eq` bounds for Rabbita API
/// compatibility (`Enumerate::tag` is not called here).
pub fn[E : @common.Enumerate + Eq, C : Eq] Val::enumerate(
  self : Val[E],
  f : (E) -> Val[C],
) -> Val[C] {
  self.switch(f)
}

///|
/// Equivalent to `Val::switch_by` (and therefore `Val::switch`): delegates to
/// `self.switch_by(f, by~)` and evaluates `f(self.evaluate()).evaluate()` on
/// every read without branch caching. `by~` is accepted for API compatibility
/// and never called; signature bounds are `E : Eq` and `C : Eq`.
pub fn[E : Eq, C : Eq] Val::enumerate_by(
  self : Val[E],
  f : (E) -> Val[C],
  by~ : (E) -> String,
) -> Val[C] {
  self.switch_by(f, by~)
}

///|
/// Incrementally maps ordered keyed `(K, V)` pairs into a `Vector[C]`.
///
/// `f` is called once per live key (not once per read): it receives the key `k`
/// and a child `Val[V]` backed by a per-key `Ref[V]`, and the row `Val[C]` it
/// returns is cached in a map for that key. On every subsequent `evaluate()`:
///
/// - The source `self` is evaluated and walked in vector order (`items.at(i)`),
///   so output order always follows the current source vector (reordering
///   reorders output without calling `f`).
/// - For an existing key, the per-key ref is updated to the new `v` and the
///   cached row `Val[C]` is reused (`f` is NOT called again); the row's own
///   `evaluate()` then runs, so rows built with `v.map(...)`/`v.view(...)` only
///   recompute rows whose `V` changed under `Eq`.
/// - For a newly seen key, a fresh ref and child `Val[V]` are created and
///   `f(k, child)` is called once.
///
/// Keys absent from the current source vector are dropped from the memoization
/// map at the end of each `evaluate()` (pruning only happens on read; there is
/// no disposal callback on pull-based `Val`s). Re-adding a removed key later
/// calls `f` again with a fresh child. Keys should be unique: duplicate `K`s in
/// one source vector share one cache slot. The outer merge loop itself is not
/// memoized on whole-vector equality and runs on every read.
///
/// Example:
/// ```mbt nocheck
/// let data = Ref(@vector.Vector([(1, "a"), (2, "b")][:]))
/// let src = val_new(fn() -> @vector.Vector[(Int, String)] { data.val })
/// let rows = src.assoc(fn(k : Int, v : Val[String]) -> Val[String] {
///   v.map(fn(s : String) -> String { k.to_string() + ":" + s })
/// })
/// assert_eq(rows.evaluate().at(0), "1:a")
/// data.val = @vector.Vector([(1, "A"), (2, "b")][:])
/// let updated = rows.evaluate()
/// assert_eq(updated.length(), 2)
/// assert_eq(updated.at(0), "1:A")
/// assert_eq(updated.at(1), "2:b")
/// ```
pub fn[K : Hash + Eq, V : Eq, C : Eq] Val::assoc(
  self : Val[@vector.Vector[(K, V)]],
  f : (K, Val[V]) -> Val[C],
) -> Val[@vector.Vector[C]] {
  let cache : Ref[Map[K, (Ref[V], Val[C])]] = Ref(Map([]))
  val_new(fn() {
    let items = self.evaluate()
    let next : Map[K, (Ref[V], Val[C])] = Map([])
    let out : Array[C] = []
    for i = 0; i < items.length(); i = i + 1 {
      let (k, v) = items.at(i)
      let entry = match cache.val.get(k) {
        Some(e) => {
          e.0.val = v
          e
        }
        None => {
          let cell : Ref[V] = Ref(v)
          let child = val_new(fn() { cell.val })
          (cell, f(k, child))
        }
      }
      next[k] = entry
      out.push(entry.1.evaluate())
    }
    cache.val = next
    @vector.Vector(out[:])
  })
}

///|
/// Like `assoc`, for source `Val[@vector.Vector[V]]` values whose key `K` is
/// computed by `by(v)` rather than stored in a `(K, V)` tuple.
///
/// `by` runs once per item on every `evaluate()` to derive its key; `f(k, child)`
/// runs once per new key and is skipped on later reads while the key stays in
/// the source. Derived keys must be unique within a vector and stable for the
/// same logical item across reads (changing an item's derived key drops the old
/// cache entry and creates a fresh child via `f`). Output follows source vector
/// order, and keys no longer derived from any item are pruned at the end of each
/// `evaluate()`.
pub fn[K : Hash + Eq, V : Eq, C : Eq] Val::assoc_by(
  self : Val[@vector.Vector[V]],
  f : (K, Val[V]) -> Val[C],
  by~ : (V) -> K,
) -> Val[@vector.Vector[C]] {
  let cache : Ref[Map[K, (Ref[V], Val[C])]] = Ref(Map([]))
  val_new(fn() {
    let items = self.evaluate()
    let next : Map[K, (Ref[V], Val[C])] = Map([])
    let out : Array[C] = []
    for i = 0; i < items.length(); i = i + 1 {
      let v = items.at(i)
      let k = by(v)
      let entry = match cache.val.get(k) {
        Some(e) => {
          e.0.val = v
          e
        }
        None => {
          let cell : Ref[V] = Ref(v)
          let child = val_new(fn() { cell.val })
          (cell, f(k, child))
        }
      }
      next[k] = entry
      out.push(entry.1.evaluate())
    }
    cache.val = next
    @vector.Vector(out[:])
  })
}
