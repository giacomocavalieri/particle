import gleam/float
import gleam/int
import gleam/list
import particle/internal/atomgl
import string_width

pub type Colour {
  Black
  White
  Transparent
}

pub opaque type Element {
  Text(style: TextStyle, text: String)
  Stack(style: StackStyle, elements: List(Element))
}

type TextStyle {
  TextStyle(colour: Colour, background: Colour)
}

type StackStyle {
  StackStyle(
    gap: Int,
    width: Size,
    height: Size,
    direction: Direction,
    padding: Padding,
    background: Colour,
  )
}

pub type Padding {
  Padding(inline_start: Int, block_start: Int, inline_end: Int, block_end: Int)
}

pub type Size {
  FixedSize(px: Int)
  FitContent
  Grow
  /// The container behaves as grow, taking as much free space as possible,
  /// with the difference that it will stop growing at the given limit.
  Limit(at_most: SizeLimit)
}

pub type SizeLimit {
  FixedLimit(px: Int)
  PercentLimit(float: Float)
}

pub type Direction {
  Inline
  Block
  Depth
}

pub fn text(string: String) -> Element {
  Text(TextStyle(colour: Black, background: Transparent), string)
}

pub fn stack(elements: List(Element)) -> Element {
  Stack(
    style: StackStyle(
      gap: 0,
      width: FitContent,
      height: FitContent,
      direction: Block,
      padding: Padding(0, 0, 0, 0),
      background: Transparent,
    ),
    elements:,
  )
}

pub fn gap(element: Element, px gap: Int) -> Element {
  case element {
    Stack(style:, ..) -> Stack(..element, style: StackStyle(..style, gap:))
    Text(..) -> element
  }
}

pub fn width(element: Element, width: Size) -> Element {
  case element {
    Stack(style:, ..) -> Stack(..element, style: StackStyle(..style, width:))
    Text(..) -> element
  }
}

pub fn height(element: Element, height: Size) -> Element {
  case element {
    Stack(style:, ..) -> Stack(..element, style: StackStyle(..style, height:))
    Text(..) -> element
  }
}

pub fn direction(element: Element, direction: Direction) -> Element {
  case element {
    Stack(style:, ..) ->
      Stack(..element, style: StackStyle(..style, direction:))
    Text(..) -> element
  }
}

pub fn padding(element: Element, px padding: Int) -> Element {
  case element {
    Stack(style:, ..) -> {
      let padding = Padding(padding, padding, padding, padding)
      Stack(..element, style: StackStyle(..style, padding:))
    }
    Text(..) -> element
  }
}

pub fn inline_padding(element: Element, px padding: Int) -> Element {
  case element {
    Stack(style, ..) -> {
      let padding =
        Padding(..style.padding, inline_start: padding, inline_end: padding)
      Stack(..element, style: StackStyle(..style, padding:))
    }
    Text(..) -> element
  }
}

pub fn block_padding(element: Element, px padding: Int) -> Element {
  case element {
    Stack(style, ..) -> {
      let padding =
        Padding(..style.padding, block_start: padding, block_end: padding)
      Stack(..element, style: StackStyle(..style, padding:))
    }
    Text(..) -> element
  }
}

pub fn background(element: Element, background: Colour) -> Element {
  case element {
    Text(style:, ..) -> Text(..element, style: TextStyle(..style, background:))
    Stack(style:, ..) ->
      Stack(..element, style: StackStyle(..style, background:))
  }
}

pub fn colour(element: Element, colour: Colour) -> Element {
  case element {
    Text(style:, ..) -> Text(..element, style: TextStyle(..style, colour:))
    Stack(..) -> element
  }
}

// ---- LAYOUTING --------------------------------------------------------------

type Box {
  TextBox(
    x: Int,
    y: Int,
    width: Int,
    height: Int,
    style: TextStyle,
    text: String,
  )
  StackBox(
    x: Int,
    y: Int,
    width: Int,
    height: Int,
    style: StackStyle,
    children_width: Int,
    children_height: Int,
    children: List(Box),
  )
}

fn element_to_box(element: Element) -> Box {
  case element {
    Text(style:, text:) -> text_to_box(style, text)
    Stack(style:, elements:) -> stack_to_box(style, elements)
  }
}

fn text_to_box(style: TextStyle, text: String) -> Box {
  let dimensions = string_width.dimensions(text)
  let height = atomgl.char_height
  let width = atomgl.char_width * dimensions.columns
  TextBox(x: 0, y: 0, width:, height:, style:, text:)
}

fn stack_to_box(style: StackStyle, elements: List(Element)) -> Box {
  // We start by transforming all children of the stack into boxes, we also
  // keep track of their cumulative sizes, and count.
  let #(#(children_width, children_height, children_count), children) =
    list.map_fold(elements, #(0, 0, 0), fn(sizes, element) {
      let #(width, height, count) = sizes
      let box = element_to_box(element)
      case style.direction {
        Inline -> {
          let width = width + box.width
          let height = int.max(height, box.height)
          #(#(width, height, count + 1), box)
        }
        Block -> {
          let width = int.max(width, box.width)
          let height = height + box.height
          #(#(width, height, count + 1), box)
        }
        Depth -> {
          let width = int.max(width, box.width)
          let height = int.max(height, box.height)
          #(#(width, height, count + 1), box)
        }
      }
    })

  // We now have to figure out the size of the container.
  // At this step we don't try and grow anything, grow makes the container just
  // wide enough for its content.
  let children_height =
    style.padding.block_start
    + style.padding.block_end
    + children_height
    + case style.direction {
      Block -> { children_count - 1 } * style.gap
      Inline | Depth -> 0
    }
  let height = case style.height {
    FitContent | Grow | Limit(_) -> children_height
    FixedSize(px) -> px
  }

  let children_width =
    style.padding.inline_start
    + style.padding.inline_end
    + children_width
    + case style.direction {
      Inline -> { children_count - 1 } * style.gap
      Block | Depth -> 0
    }
  let width = case style.width {
    FitContent | Grow | Limit(_) -> children_width
    FixedSize(px) -> px
  }

  StackBox(
    x: 0,
    y: 0,
    children_width:,
    width:,
    children_height:,
    height:,
    style:,
    children:,
  )
}

fn grow_box_children(box: Box) -> Box {
  case box {
    // Text is fixed an never grows.
    TextBox(..) -> box
    // The children inside a stack might need to grow!
    // They will have to grow to fill the stack's width.
    StackBox(
      width:,
      height:,
      children_width:,
      children_height:,
      children:,
      style:,
      ..,
    ) -> {
      let direction = style.direction
      let children = case direction {
        // Blocks that can grow in height will end up the same height as the
        // container block. While blocks that can grow in width will have to
        // share the remaining width.
        Inline -> {
          let height =
            height - style.padding.block_start - style.padding.block_end
          let remaining_width = width - children_width
          let growable = list.count(children, can_grow_width)
          let width_per_child =
            { int.to_float(remaining_width) /. int.to_float(growable) }
            |> float.round

          list.map(children, fn(child) {
            child
            |> grow_height(given: height, to: height)
            // TODO)) This isn't really the best, each child grows for a fixed
            // amount. It would be much nicer to have the growable children
            // grow to be the same size as much as possible
            |> grow_width(given: width, to: child.width + width_per_child)
            |> grow_box_children
          })
        }

        // Blocks that can grow in width will end up the same width as the
        // container block. While blocks that can grow in height will have to
        // share the remaining height.
        Block -> {
          let width =
            width - style.padding.inline_start - style.padding.inline_end
          let remaining_height = height - children_height
          let growable = list.count(children, can_grow_height)
          let height_per_child =
            { int.to_float(remaining_height) /. int.to_float(growable) }
            |> float.round

          list.map(children, fn(child) {
            child
            |> grow_width(given: width, to: width)
            // TODO)) This isn't really the best, each child grows for a fixed
            // amount. It would be much nicer to have the growable children
            // grow to be the same size as much as possible
            |> grow_height(given: height, to: child.height + height_per_child)
            |> grow_box_children
          })
        }

        // Blocks that can grow in width will end up the same width as the
        // container block. Blocks that can grow in height will end up the same
        // height as the container block.
        Depth -> {
          let width =
            width - style.padding.inline_start - style.padding.inline_end
          let height =
            height - style.padding.block_start - style.padding.block_end

          list.map(children, fn(child) {
            child
            |> grow_width(given: width, to: width)
            |> grow_height(given: width, to: height)
            |> grow_box_children
          })
        }
      }
      StackBox(..box, children:)
    }
  }
}

/// If the box can grow its height, sets it to the given amount.
fn grow_height(box: Box, given parent_size: Int, to height: Int) -> Box {
  case box {
    StackBox(style: StackStyle(height: Grow, ..), ..) ->
      StackBox(..box, height:)
    StackBox(style: StackStyle(height: Limit(at_most:), ..), ..) -> {
      let limit = limit_to_int(at_most, parent_size)
      let height = int.min(limit, height)
      StackBox(..box, height:)
    }
    StackBox(style: StackStyle(..), ..) | TextBox(..) -> box
  }
}

/// If the box can grow its width, sets it to the given amount.
fn grow_width(box: Box, given parent_size: Int, to width: Int) -> Box {
  case box {
    StackBox(style: StackStyle(width: Grow, ..), ..) -> StackBox(..box, width:)
    StackBox(style: StackStyle(width: Limit(at_most:), ..), ..) -> {
      let limit = limit_to_int(at_most, parent_size)
      let width = int.min(limit, width)
      StackBox(..box, width:)
    }
    StackBox(style: StackStyle(..), ..) | TextBox(..) -> box
  }
}

fn limit_to_int(limit: SizeLimit, max: Int) -> Int {
  case limit {
    FixedLimit(px:) -> px
    PercentLimit(float:) ->
      float.clamp(float, min: 0.0, max: 1.0)
      |> float.multiply(int.to_float(max))
      |> float.round
  }
}

fn can_grow_height(box: Box) -> Bool {
  case box {
    StackBox(style: StackStyle(height: Grow, ..), ..) -> True
    StackBox(style: StackStyle(..), ..) | TextBox(..) -> False
  }
}

fn can_grow_width(box: Box) -> Bool {
  case box {
    StackBox(style: StackStyle(width: Grow, ..), ..) -> True
    StackBox(style: StackStyle(..), ..) | TextBox(..) -> False
  }
}

fn position_box(box: Box, x: Int, y: Int) -> Box {
  case box {
    TextBox(..) -> TextBox(..box, x:, y:)
    StackBox(x:, y:, children:, style:, ..) -> {
      let offset_x = x + style.padding.inline_start
      let offset_y = y + style.padding.block_start
      let offsets = #(offset_x, offset_y)
      let #(_, children) =
        list.map_fold(children, offsets, fn(offsets, child) {
          let #(offset_x, offset_y) = offsets
          let child =
            set_position(child, offset_x, offset_y)
            |> position_box(offset_x, offset_y)
          case style.direction {
            Inline -> {
              let offset_x = offset_x + child.width + style.gap
              #(#(offset_x, offset_y), child)
            }
            Block -> {
              let offset_y = offset_y + child.height + style.gap
              #(#(offset_x, offset_y), child)
            }
            Depth -> #(#(offset_x, offset_y), child)
          }
        })

      StackBox(..box, x:, y:, children:)
    }
  }
}

fn set_position(box: Box, x: Int, y: Int) -> Box {
  case box {
    TextBox(..) -> TextBox(..box, x:, y:)
    StackBox(..) -> StackBox(..box, x:, y:)
  }
}

// ---- RENDERING --------------------------------------------------------------

@internal
pub fn render(element: Element) -> List(atomgl.Component) {
  element
  |> element_to_box
  |> grow_box_children
  |> position_box(0, 0)
  // TODO)) Would be cool to figure out what colour to give text automatically
  // based on its container!!
  |> box_to_component
}

fn box_to_component(box: Box) -> List(atomgl.Component) {
  case box {
    TextBox(x:, y:, text:, style:, ..) -> {
      let colour = case style.background {
        Black -> atomgl_colour(White)
        White -> atomgl_colour(Black)
        Transparent -> atomgl_colour(style.colour)
      }
      let background = atomgl_colour(style.background)
      [atomgl.text(x:, y:, text:, colour:, background:)]
    }
    StackBox(x:, y:, width:, height:, children:, style:, ..) -> {
      let components = list.flat_map(children, box_to_component)
      case style.background {
        Transparent -> components
        background -> {
          let colour = atomgl_colour(background)
          list.append(components, [
            atomgl.Rect(x:, y:, width:, height:, colour:),
          ])
        }
      }
    }
  }
}

fn atomgl_colour(background: Colour) -> atomgl.Colour {
  case background {
    Black -> atomgl.black()
    White -> atomgl.white()
    Transparent -> atomgl.transparent()
  }
}
