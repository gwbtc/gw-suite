::  /mar/paste: a paste, as its source and as the tag it renders by
::
::    as mime, a paste is its source as typed, and the media type carries
::    the tag: text/html, text/markdown, or anything else for plain text.
::
/<  pt  /lib/paste.hoon
|_  =paste:pt
++  grab
  |%
  ++  noun  paste:pt
  ::  +mime: markdown is parsed here, through the one arm that builds %mark
  ::
  ++  mime
    |=  [p=mite q=octs]
    ^-  paste:pt
    =/  src=@t  (end [3 p.q] q.q)
    ?+  p  [%text src]
      [%text %html *]      [%html src]
      [%text %markdown *]  (make-mark:pt src)
    ==
  --
++  grow
  |%
  ++  noun  paste
  ++  mime  [(media:pt -.paste) (as-octs:mimes:html (source:pt paste))]
  --
--
