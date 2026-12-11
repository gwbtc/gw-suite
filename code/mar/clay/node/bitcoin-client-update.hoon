::  what the light client reports, as a mark this desk can validate.
::
::  A %gall-watch subscription materializes each fact as a grub, and
::  grubbery drops a fact whose mark it cannot find here. So reaching
::  %bitcoin-client at all depends on this file existing.
::
::  Only the noun conversions: a fiber reads the update as itself, and
::  nothing on this desk renders one, so there is no json to grow.
::
/<  bcl  /lib/sur/node/client.hoon
=,  bcl
|_  upd=bitcoin-client-update
++  grab
  |%
  ++  noun  bitcoin-client-update
  --
++  grow
  |%
  ++  noun  upd
  --
++  grad  %noun
--
