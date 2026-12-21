::  /mar/pail/object: a stored file. as mime it is its bytes, and bytes
::  arriving as mime make a private object of that type.
::
/<  pl  /lib/pail.hoon
|_  obj=object:pl
++  grab
  |%
  ++  noun  object:pl
  ++  mime
    |=  [p=mite q=octs]
    ^-  object:pl
    [q (rap 3 (join '/' p)) ~ |]
  --
++  grow
  |%
  ++  noun  obj
  ++  mime  [(type-mite:pl type.obj) data.obj]
  --
--
