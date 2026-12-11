::  what the light client takes, as a mark this desk can validate.
::
::  Poking a gall agent through a road resolves the poke's mark here
::  first, so asking %bitcoin-client for anything depends on this file.
::
/<  bcl  /lib/sur/node/client.hoon
=,  bcl
|_  act=bitcoin-client-action
++  grab
  |%
  ++  noun  bitcoin-client-action
  --
++  grow
  |%
  ++  noun  act
  --
++  grad  %noun
--
