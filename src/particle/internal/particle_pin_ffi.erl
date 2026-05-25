-module(particle_pin_ffi).

-export([set/2, mode/2]).

set(Pin, Value) ->
    case gpio:digital_write(Pin, Value) of
        ok -> {ok, nil};
        _ -> {error, nil}
    end.

mode(Pin, Mode) ->
    case gpio:set_pin_mode(Pin, Mode) of
        ok -> {ok, nil};
        _ -> {error, nil}
    end.
