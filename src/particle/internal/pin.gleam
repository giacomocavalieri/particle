pub type Value {
  High
  Low
}

pub type Mode {
  Output
  Input
}

@external(erlang, "gloss_pin_ffi", "set")
pub fn set(pin: Int, to value: Value) -> Result(Nil, Nil)

@external(erlang, "gloss_pin_ffi", "mode")
pub fn mode(pin: Int, mode: Mode) -> Result(Nil, Nil)
