-module(particle_atomgl_ffi).

-export([transparent/0, colour_from_int/1]).

-export_type([colour/0]).

-type colour() :: transparent | integer().

-spec transparent() -> colour().
transparent() -> transparent.

-spec colour_from_int(Int :: integer()) -> colour().
colour_from_int(Int) -> Int.
