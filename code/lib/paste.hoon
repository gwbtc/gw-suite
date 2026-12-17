::  /lib/paste: what a paste is, and how it becomes a page
::
::  every arm here is a pure function, so the tests run without a ship.
::  the nexus that serves pastes is /nex/paste/app.hoon.
::
/<  m   /lib/sur/markdown.hoon
/<  md  /lib/markdown.hoon
|%
::  $paste: what a user published, tagged by how it renders
::
::    %mark keeps the source beside its parse: the parse saves work on
::    every render, the source gives the text back exactly as typed.
::
+$  paste
  $%  [%text p=@t]
      [%html p=@t]
      [%mark p=@t q=markdown:m]
  ==
::  $kind: the tag alone
::
+$  kind  ?(%text %html %mark)
::  +style-url: where the default style for published pages lives
::
++  style-url  '/grubbery/paste/page.css'
::  +make: a paste from the tag the editor sent and the text; an unknown
::  tag is plain text
::
++  make
  |=  [tag=@t src=@t]
  ^-  paste
  ?+  tag  [%text src]
    %html  [%html src]
    %mark  (make-mark src)
  ==
::  +make-mark: the one place a %mark is built, so the source and its
::  parse cannot disagree. text the parser refuses is kept as %text.
::
++  make-mark
  |=  src=@t
  ^-  paste
  =/  doc=(unit markdown:m)  (de:md src)
  ?~  doc  [%text src]
  [%mark src u.doc]
::  +media: the media type each tag is stored and served as
::
++  media
  |=  =kind
  ^-  path
  ?-  kind
    %text  /text/plain
    %html  /text/html
    %mark  /text/markdown
  ==
::  +source: the text as the user typed it
::
++  source
  |=  =paste
  ^-  @t
  ?-  -.paste
    %text  p.paste
    %html  p.paste
    %mark  p.paste
  ==
::  +unix: text from a form, without the carriage returns browsers add
::
++  unix
  |=  txt=@t
  ^-  @t
  (crip (skip (trip txt) |=(c=@t =(c '\0d'))))
::
::  addresses
::
::  +url: where the paste stored in .dir, under /pastes, is served
::
++  url
  |=  dir=path
  ^-  @t
  ?~  dir  '/'
  (spat dir)
::  +parse-path: an address the user typed, as segments, or ~ when it
::  breaks the rules: / alone, or non-empty segments of a-z, 0-9, -, _
::  and ~. the leading / may be left off.
::
++  parse-path
  |=  txt=@t
  ^-  (unit path)
  =/  tex=tape  (trip txt)
  =?  tex  ?=([%'/' *] tex)  t.tex
  ?~  tex  `/
  %+  rush  (crip tex)
  %+  more  fas
  (cook crip (plus ;~(pose low nud hep cab sig)))
::  +suggest: a fresh six-character address, for a blank editor
::
++  suggest
  |=  eny=@
  ^-  @t
  =/  abc=tape  "abcdefghijklmnopqrstuvwxyz0123456789"
  =|  out=tape
  =/  n=@ud  6
  |-
  ?:  =(0 n)  (crip ['/' out])
  $(n (dec n), out [(snag (mod eny 36) abc) out], eny (div eny 36))
::
::  titles
::
::  +title: the first markdown h1 or the html <title>; otherwise the address
::
++  title
  |=  [=paste dir=path]
  ^-  @t
  =/  found=(unit @t)
    ?-  -.paste
      %text  ~
      %html  (html-title p.paste)
      %mark  (mark-title q.paste)
    ==
  ?~  found  (url dir)
  u.found
::  +mark-title: the text of the first top-level h1, if any
::
++  mark-title
  |=  doc=markdown:m
  ^-  (unit @t)
  ?~  doc  ~
  ?.  ?=([%leaf %heading *] i.doc)  $(doc t.doc)
  ?.  =(1 level.i.doc)  $(doc t.doc)
  =/  txt=tape  (strip (inline-text contents.i.doc))
  ?~  txt  ~
  `(crip txt)
::  +inline-text: what inline markdown reads as, without its markup
::
++  inline-text
  |=  els=contents:inline:m
  ^-  tape
  %-  zing
  %+  turn  els
  |=  el=element:inline:m
  ^-  tape
  ?+  el  ""
    [%text *]             (trip text.el)
    [%code-span *]        (trip text.el)
    [%escape *]           (trip char.el)
    [%soft-line-break *]  " "
    [%emphasis *]         (inline-text contents.el)
    [%strong *]           (inline-text contents.el)
    [%strikethru *]       (inline-text contents.el)
    [%link *]             (inline-text contents.el)
  ==
::  +html-title: the text inside the first <title> element, if any
::
++  html-title
  |=  src=@t
  ^-  (unit @t)
  =/  txt=tape  (trip src)
  =/  low=tape  (cass txt)
  =/  open=(unit @ud)  (tag-end low "<title")
  ?~  open  ~
  =/  len=(unit @ud)  (find "</title" (slag u.open low))
  ?~  len  ~
  =/  got=tape  (strip (swag [u.open u.len] txt))
  ?~  got  ~
  `(crip got)
::  +strip: a tape without whitespace at either end
::
++  strip
  |=  txt=tape
  ^-  tape
  =.  txt  (flop txt)
  |-
  ?:  &(?=(^ txt) (white i.txt))  $(txt t.txt)
  =.  txt  (flop txt)
  |-
  ?:  &(?=(^ txt) (white i.txt))  $(txt t.txt)
  txt
::  +white: is this character whitespace
::
++  white
  |=  c=@t
  ^-  ?
  ?=(?(%' ' %'\09' %'\0a' %'\0d') c)
::  +tag-end: in lowercased html, the index just past the first opening tag
::  named .tag, so "<head" finds <head> and <head lang=en> but not <header>
::
++  tag-end
  |=  [low=tape tag=tape]
  ^-  (unit @ud)
  =/  from=@ud  0
  |-
  =/  hit=(unit @ud)  (find tag (slag from low))
  ?~  hit  ~
  =/  at=@ud  :(add from u.hit (lent tag))
  =/  next=tape  (slag at low)
  ?.  |(?=(~ next) (white i.next) ?=(?(%'>' %'/') i.next))
    $(from at)
  =/  close=(unit @ud)  (find ">" next)
  ?~  close  ~
  `(add at +(u.close))
::
::  pages
::
::  +render: the response a reader gets for a paste
::
++  render
  |=  [=paste dir=path]
  ^-  simple-payload:http
  :-  [200 ['content-type' 'text/html; charset=utf-8']~]
  `(as-octs:mimes:html (page paste dir))
::  +page: a paste as an html document. %text and %mark are wrapped in a
::  document of ours; %html is the author's own, with our style added.
::
++  page
  |=  [=paste dir=path]
  ^-  @t
  ?-    -.paste
      %html  (add-style p.paste)
  ::
      %text
    %^  document  (title paste dir)  "text"
    ;pre
      ;+  ;/  (trip p.paste)
    ==
  ::
      %mark
    %^  document  (title paste dir)  "mark"
    ;article
      ;*  c:(sail-en:md q.paste)
    ==
  ==
::  +document: a page of ours around .body. en-xml emits no doctype, and a
::  page without one renders in quirks mode.
::
++  document
  |=  [title=@t class=tape body=manx]
  ^-  @t
  %-  crip
  %+  weld  "<!doctype html>"
  %-  en-xml:html
  ;html
    ;head
      ;meta(charset "utf-8");
      ;meta(name "viewport", content "width=device-width, initial-scale=1");
      ;title: {(trip title)}
      ;link(rel "stylesheet", href (trip style-url));
    ==
    ;body(class class)
      ;+  body
    ==
  ==
::  +add-style: the author's html with a link to our stylesheet put in
::  after <head>, failing that after <html>, then after the doctype, and
::  failing all three at the start. our rules have no specificity, so the
::  author's own win wherever they appear.
::
++  add-style
  |=  src=@t
  ^-  @t
  =/  txt=tape  (trip src)
  =/  low=tape  (cass txt)
  =/  at=@ud
    =/  head=(unit @ud)  (tag-end low "<head")
    ?^  head  u.head
    =/  html=(unit @ud)  (tag-end low "<html")
    ?^  html  u.html
    (fall (tag-end low "<!doctype") 0)
  =/  link=tape  "<link rel=\"stylesheet\" href=\"{(trip style-url)}\">"
  (crip :(weld (scag at txt) link (slag at txt)))
--
