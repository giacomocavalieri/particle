import gleam/erlang/process
import particle/ui

pub type Refresh {
  FullRefresh
  FastRefresh
  SkipRefresh
}

pub type Device {
  HeltecWirelessPaper
}

pub opaque type Message {
  Paint(refresh: Refresh, element: ui.Element)
  PaintAndTellMe(
    refresh: Refresh,
    element: ui.Element,
    notify: process.Subject(Nil),
  )
}

@internal
pub fn paint(refresh: Refresh, element: ui.Element) {
  Paint(refresh:, element:)
}

@internal
pub fn paint_and_tell_me(
  refresh: Refresh,
  element: ui.Element,
  notify: process.Subject(Nil),
) {
  PaintAndTellMe(refresh:, element:, notify:)
}

@internal
pub fn notify(message: Message) -> Result(process.Subject(Nil), Nil) {
  case message {
    Paint(..) -> Error(Nil)
    PaintAndTellMe(notify:, ..) -> Ok(notify)
  }
}

@internal
pub fn element(message: Message) -> ui.Element {
  message.element
}

@internal
pub fn refresh(message: Message) -> Refresh {
  message.refresh
}

pub type Builder {
  Builder(
    name: process.Name(Message),
    device: Device,
    height: Int,
    width: Int,
    clock_pin: Int,
    chip_select_pin: Int,
    data_command_pin: Int,
    reset_pin: Int,
    busy_pin: Int,
    mosi_pin: Int,
    miso_pin: Int,
    power_pin: Int,
    clock_speed_hz: Int,
  )
}
