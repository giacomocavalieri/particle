pub opaque type Effect(message) {
  /// An effect that can run anytime, even as the screen update is happening.
  /// This is the default.
  DuringPaint(run: fn(fn(message) -> Nil) -> Nil)
  /// An effect that is guaranteed to run after the screen has been updated.
  AfterPaint(run: fn(fn(message) -> Nil) -> Nil)
}

@internal
pub fn run(effect: Effect(message), dispatch: fn(message) -> Nil) -> Nil {
  effect.run(dispatch)
}

@internal
pub fn has_to_run_after_paint(effect: Effect(message)) -> Bool {
  case effect {
    DuringPaint(run: _) -> False
    AfterPaint(run: _) -> True
  }
}

pub fn none() -> Effect(message) {
  DuringPaint(fn(_) { Nil })
}

pub fn from(run: fn(fn(message) -> Nil) -> a) -> Effect(message) {
  DuringPaint(run: fn(dispatch) {
    run(dispatch)
    Nil
  })
}

pub fn after_paint(run: fn(fn(message) -> Nil) -> a) -> Effect(message) {
  AfterPaint(run: fn(dispatch) {
    run(dispatch)
    Nil
  })
}
