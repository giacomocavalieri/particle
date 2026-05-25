import gleam/erlang/atom.{type Atom}

pub type Component {
  Text(
    x: Int,
    y: Int,
    font: Atom,
    colour: Colour,
    background: Colour,
    text: String,
  )
  Rect(x: Int, y: Int, width: Int, height: Int, colour: Colour)
}

@external(erlang, "particle_atomgl_ffi", "colour")
pub type Colour

@external(erlang, "particle_atomgl_ffi", "transparent")
pub fn transparent() -> Colour

pub fn black() -> Colour {
  colour_from_int(0xFFFFFF)
}

pub fn white() -> Colour {
  colour_from_int(0x000000)
}

@external(erlang, "particle_atomgl_ffi", "colour_from_int")
fn colour_from_int(value: Int) -> Colour

pub const char_height = 16

pub const char_width = 8

pub fn text(
  x x: Int,
  y y: Int,
  text text: String,
  colour colour: Colour,
  background background: Colour,
) -> Component {
  Text(x:, y:, font: atom.create("default16px"), colour:, background:, text:)
}
