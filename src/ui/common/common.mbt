// Re-exports of `moonbit-community/rabbita/common` types so `@rabbita_common` has the
// exact same type identity as rabbita event payload types.

///|
/// Shared event payload and identifier types re-exported from
/// `moonbit-community/rabbita/common` with identical type identity:
/// `Id`, `InstId`, `Keyboard`, `Mouse`, `Pos`, `Scroll`, and `Viewport`.
pub using @rabbita_common {type Id, type InstId, type Keyboard, type Mouse, type Pos, type Scroll, type Viewport}

///|
/// `Enumerate` trait (`tag(Self) -> String`) re-exported from
/// `moonbit-community/rabbita/common` for stable incremental branch tags.
pub using @rabbita_common {trait Enumerate}
