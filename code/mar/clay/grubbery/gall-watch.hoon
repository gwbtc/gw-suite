::  subscribe grubbery to a gall agent's path, as a mark this desk can
::  validate.
::
::  A poke resolves its mark against the TARGET agent's desk, and the
::  grubbery desk ships no marc for this one, so an app that asks
::  grubbery to watch an agent ships it here. The type is grubbery's
::  own /mar/gall-watch.
::
|_  w=[ship=@p dude=@tas pax=path]
++  grab
  |%
  ++  noun  ,[ship=@p dude=@tas pax=path]
  --
++  grow
  |%
  ++  noun  w
  --
++  grad  %noun
--
