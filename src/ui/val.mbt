// `@ui`: incremental values (`Val`), state helpers, the runtime, and `App`.

///|
/// A lazily evaluated value with optional memoization.
///
/// `constant`, `map*` and `view*` cache their last input(s) and only recompute
/// when an input changes (using `Eq`); state-backed values read the current
/// model of a `create_state*` cell.
///
/// ```mbt nocheck
/// let count = @ui.Val::constant(2)
/// let doubled = count.map(fn(n) { n * 2 })
/// let result = doubled.evaluate() // 4
/// ```
pub(all) struct Val[A] {
  /// Evaluates the current value; called by `Val::evaluate`.
  eval : () -> A
}

///|
/// Creates a `Val[A]` from a lazy evaluation function `f`.
/// `f` runs on each `evaluate()` call unless wrapped by a memoizing combinator.
pub fn[A] val_new(f : () -> A) -> Val[A] {
  { eval: f, }
}

///|
/// Evaluates the value.
pub fn[A] Val::evaluate(self : Val[A]) -> A {
  (self.eval)()
}

///|
/// A constant value (memoized once).
pub fn[A] Val::constant(v : A) -> Val[A] {
  let cache = v
  val_new(fn() { cache })
}

///|
/// Memoized transform: `f` only runs when the input changes (`A : Eq`).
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
/// Dynamic switch: evaluates the current branch on every read.
pub fn[E : @common.Enumerate + Eq, C : Eq] Val::switch(
  self : Val[E],
  f : (E) -> Val[C],
) -> Val[C] {
  val_new(fn() { f(self.evaluate()).evaluate() })
}

///|
/// Like `switch`, keyed by `by` (kept for API compatibility).
pub fn[E : Eq, C : Eq] Val::switch_by(
  self : Val[E],
  f : (E) -> Val[C],
  by~ : (E) -> String,
) -> Val[C] {
  let _ = by
  val_new(fn() { f(self.evaluate()).evaluate() })
}

///|
/// Maps an enumerable value to the current branch (`Enumerate::tag` is used
/// downstream for reconciliation keys).
pub fn[E : @common.Enumerate + Eq, C : Eq] Val::enumerate(
  self : Val[E],
  f : (E) -> Val[C],
) -> Val[C] {
  self.switch(f)
}

///|
/// Like `enumerate`, keyed by `by` (kept for API compatibility).
pub fn[E : Eq, C : Eq] Val::enumerate_by(
  self : Val[E],
  f : (E) -> Val[C],
  by~ : (E) -> String,
) -> Val[C] {
  self.switch_by(f, by~)
}

///|
/// Incrementally maps ordered keyed values into a vector.
///
/// `f` is called once per key; the child `Val[V]` it receives stays cached
/// while the key exists and reads the latest value for that key. Removing a
/// key drops its cached child entry from the memoization map on next read (no
/// explicit disposal hook exists on pull-based `Val`s); output follows the
/// source vector order.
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
/// Incrementally maps values using keys derived by `by`. Derived keys must be
/// unique and stable; output follows the source vector order.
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
