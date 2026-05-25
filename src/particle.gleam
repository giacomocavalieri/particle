import gleam/erlang/atom
import gleam/erlang/port.{type Port}
import gleam/erlang/process.{type Name}
import gleam/otp/actor
import gleam/otp/static_supervisor as supervisor
import gleam/otp/supervision
import gleam/result
import particle/effect.{type Effect}
import particle/internal/atomgl
import particle/internal/pin
import particle/internal/spi
import particle/screen
import particle/ui.{type Element}

pub fn supervised(
  loop_name: Name(message),
  screen: screen.Builder,
  init: fn() -> #(model, Effect(message)),
  update: fn(model, message) -> #(model, screen.Refresh, Effect(message)),
  view: fn(model) -> Element,
) -> supervision.ChildSpecification(_) {
  supervisor.new(supervisor.OneForAll)
  |> supervisor.add(screen_spec(screen))
  |> supervisor.add(loop_spec(init, update, view, loop_name, screen.name))
  |> supervisor.supervised
}

fn loop_spec(
  init: fn() -> #(model, Effect(message)),
  update: fn(model, message) -> #(model, screen.Refresh, Effect(message)),
  view: fn(model) -> Element,
  loop_name: Name(message),
  screen: Name(screen.Message),
) -> supervision.ChildSpecification(Nil) {
  use <- supervision.worker

  let screen = process.named_subject(screen)
  let send_to_self = fn(message) {
    process.named_subject(loop_name)
    |> process.send(message)
  }

  actor.new_with_initialiser(5000, fn(_self) {
    let #(model, effect) = init()
    process.send(screen, screen.paint(screen.FullRefresh, view(model)))
    effect.run(effect, send_to_self)
    Ok(actor.initialised(model))
  })
  |> actor.named(loop_name)
  |> actor.on_message(fn(model, message) {
    let #(new_model, refresh, effect) = update(model, message)
    case effect.has_to_run_after_paint(effect) {
      False -> process.send(screen, screen.paint(refresh, view(new_model)))
      True ->
        process.call_forever(screen, fn(me) {
          screen.paint_and_tell_me(refresh, view(new_model), me)
        })
    }
    effect.run(effect, send_to_self)
    actor.continue(new_model)
  })
  |> actor.start
}

type Screen {
  Screen(port: Port, state: ScreenState, builder: screen.Builder)
}

type ScreenState {
  ScreenState(consecutive_fast_refreshes: Int)
}

fn screen_spec(screen: screen.Builder) -> supervision.ChildSpecification(Nil) {
  use <- supervision.worker

  actor.new_with_initialiser(5000, fn(_self) {
    let screen = init_screen(screen)
    Ok(actor.initialised(screen))
  })
  |> actor.named(screen.name)
  |> actor.on_message(fn(screen, message) {
    let #(state, refresh) =
      update_screen_state(screen.state, screen.refresh(message))
    let assert Ok(_) = case refresh {
      screen.SkipRefresh -> Ok(Nil)
      screen.FastRefresh -> {
        let component = ui.render(screen.element(message))
        use _ <- result.try(turn_on_screen(screen))
        use _ <- result.try(update_screen(screen, component))
        use _ <- result.try(turn_off_screen(screen))
        Ok(Nil)
      }
      screen.FullRefresh -> {
        let component = ui.render(screen.element(message))
        use _ <- result.try(turn_on_screen(screen))
        use _ <- result.try(disable_fast_mode(screen))
        use _ <- result.try(update_screen(screen, component))
        use _ <- result.try(enable_fast_mode(screen))
        use _ <- result.try(turn_off_screen(screen))
        Ok(Nil)
      }
    }
    case screen.notify(message) {
      Ok(process) -> process.send(process, Nil)
      Error(Nil) -> Nil
    }
    actor.continue(Screen(..screen, state:))
  })
  |> actor.start
}

fn init_screen(builder: screen.Builder) -> Screen {
  let port =
    do_init_screen(
      spi.open(
        spi.Bus(
          sclk: builder.clock_pin,
          mosi: builder.mosi_pin,
          miso: builder.miso_pin,
        ),
        [
          spi.Device(
            name: atom.create("display"),
            clock_speed_hz: builder.clock_speed_hz,
            mode: spi.Zero,
            chip_select_pin: builder.chip_select_pin,
            address_bits: 8,
            command_bits: 8,
          ),
        ],
      ),
      case builder.device {
        screen.HeltecWirelessPaper -> "heltec,e0213a367"
      },
      builder.chip_select_pin,
      builder.data_command_pin,
      builder.reset_pin,
      builder.busy_pin,
    )

  let state = ScreenState(consecutive_fast_refreshes: 0)
  Screen(port:, state:, builder:)
}

fn update_screen_state(
  screen_state: ScreenState,
  refresh: screen.Refresh,
) -> #(ScreenState, screen.Refresh) {
  let ScreenState(consecutive_fast_refreshes:) = screen_state
  let refresh = case refresh, consecutive_fast_refreshes >= 5 {
    screen.SkipRefresh, _ -> screen.SkipRefresh
    _, True -> screen.FullRefresh
    _, False -> refresh
  }
  let state = case refresh {
    screen.SkipRefresh -> screen_state
    screen.FullRefresh -> ScreenState(consecutive_fast_refreshes: 0)
    screen.FastRefresh -> {
      let consecutive_fast_refreshes = consecutive_fast_refreshes + 1
      ScreenState(consecutive_fast_refreshes:)
    }
  }
  #(state, refresh)
}

fn turn_on_screen(screen: Screen) -> Result(Nil, Nil) {
  let power_pin = screen.builder.power_pin
  use _ <- result.try(pin.mode(power_pin, pin.Output))
  use _ <- result.try(pin.set(power_pin, to: pin.Low))
  process.sleep(100)
  Ok(Nil)
}

fn turn_off_screen(screen: Screen) -> Result(Nil, Nil) {
  let power_pin = screen.builder.power_pin
  use _ <- result.try(pin.mode(power_pin, pin.Output))
  use _ <- result.try(pin.set(power_pin, to: pin.High))
  Ok(Nil)
}

@external(erlang, "particle_ffi", "init_screen")
fn do_init_screen(
  spi: Port,
  compatible: String,
  chip_select_pin: Int,
  data_command_pin: Int,
  reset_pin: Int,
  busy_pin: Int,
) -> Port

@external(erlang, "particle_ffi", "enable_fast_mode")
fn enable_fast_mode(screen: Screen) -> Result(Nil, Nil)

@external(erlang, "particle_ffi", "disable_fast_mode")
fn disable_fast_mode(screen: Screen) -> Result(Nil, Nil)

@external(erlang, "particle_ffi", "update_screen")
fn update_screen(
  screen: Screen,
  components: List(atomgl.Component),
) -> Result(Nil, Nil)
