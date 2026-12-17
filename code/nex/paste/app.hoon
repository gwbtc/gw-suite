::  paste nexus: text, markdown or html, published at any address on the ship.
::
::  each paste is a grub, pastes/<address>/index.paste, holding a $paste
::  from /lib/paste.hoon. its fiber renders the page, hands it to eyre's
::  cache at <address>, and goes inert. so publishing follows from the
::  kernel's own rules:
::
::    a write restarts the paste's fiber, which publishes again
::    a cull clears every page the culled grub owns
::    a render that crashes bangs that paste alone
::
::  any writer that leaves a valid %paste grub here publishes: the editor,
::  /grubbery/api, a tool. a fixed leaf name lets /blog and /blog/hello
::  both be pastes, since one name cannot be a file and a directory.
::
::    pastes/                 the user's data
::    page.css                default style for published pages
::    app.css, app.js         the editor's style and its type detection
::    icon.svg                the tile icon
::    web.sig                 binds /grubbery/paste, the owner-only editor
::    requests/<eyre-id>      one fiber per editor request
::
::  the editor, all owner-only:
::
::    GET   /grubbery/paste              blank editor, and the list
::    GET   /grubbery/paste/edit/<addr>  one paste's editor
::    POST  /grubbery/paste/save         write the grub, then 303
::    POST  /grubbery/paste/delete       cull the grub, then 303
::
/<  pt  /lib/paste.hoon
/<  ui  /lib/paste-ui.hoon
::  the files this nexus ships, each the one beside it
::
/&  page-css   ./page.css   ::  default style for published pages
/&  app-css    ./app.css    ::  the editor's style
/&  app-js     ./app.js     ::  type detection, copying urls
/&  icon-svg   ./icon.svg   ::  the tile icon
/&  weir-mime  ./weir.json  ::  the roads it asks for, and why
/&  link-mime  ./link.json  ::  the name it answers to, for /sys/link
/&  tile-mime  ./tile.json  ::  its launcher tile
::
=<  ^-  nexus:nexus
    |%
    ++  on-load
      |=  =ball:tarball
      ^-  bole:tarball
      %+  spin:loader  ball
      :~  (manifest:loader 0)
          [%fall %| /pastes empty-dir:loader]                     ::  the user's pastes; never drop this row
          [%over %& [/ %'page.css'] [[/ %mime] page-css]]
          [%over %& [/ %'app.css'] [[/ %mime] app-css]]
          [%over %& [/ %'app.js'] [[/ %mime] app-js]]
          [%over %& [/ %'icon.svg'] [[/ %mime] icon-svg]]
          [%over %& [/ %'web.sig'] [[/ %sig] ~]]                  ::  the editor's binding
          [%fall %| /requests empty-dir:loader]                   ::  one fiber per editor request
          [%over %& [/ %'weir.json'] [[/ %json] (as-json:loader weir-mime)]]
          [%over %& [/ %'link.json'] [[/ %json] (as-json:loader link-mime)]]
          [%over %& [/ %'tile.json'] [[/ %json] (as-json:loader tile-mime)]]
          [%stay %& [/ %'grant.json']]                            ::  what the user granted, written by the shell
      ==
    ::
    ++  on-file
      |=  [=rail:tarball =blot:tarball]
      ^-  spool:fiber:nexus
      |=  =prod:fiber:nexus
      =/  m  (fiber:fiber:nexus ,~)
      ^-  process:fiber:nexus
      ?+    rail  stay:m
      ::
      ::  a paste: put its page in eyre's cache, then go inert
      ::
          [[%pastes *] %'index.paste']
        =/  dir=path  t.path.rail
        ;<  =paste:pt  bind:m  (get-state-as:io ,paste:pt)
        ;<  ~  bind:m
          (set-response-self:io (url:pt dir) `[| %payload (render:pt paste dir)])
        stay:m
      ::
      ::  the assets publish themselves the same way, under the editor's
      ::  route; they sit beside web.sig, so the kernel lets them
      ::
          [~ ?(%'page.css' %'app.css' %'app.js' %'icon.svg')]
        ;<  =mime  bind:m  (get-state-as:io ,mime)
        ;<  ~  bind:m
          %+  set-response-self:io
            (cat 3 '/grubbery/paste/' name.rail)
          `[| %payload (mime-response:http-utils mime)]
        stay:m
      ::
          [~ %'web.sig']
        ;<  ~  bind:m  (bind-http-self:io [~ /grubbery/paste])
        http-dispatch:io
      ::
          [[%requests ~] @]
        (serve rail)
      ==
    --
|%
::  +serve: answer one editor request. the owner gets the editor; a guest
::  asking for a page is sent to log in, and anything else is refused.
::
++  serve
  |=  here=rail:tarball
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  =/  eyre-id=@ta  name.here
  ;<  [src=@p req=inbound-request:eyre]  bind:m
    (get-state-as:io ,[src=@p inbound-request:eyre])
  ;<  our=@p  bind:m  get-our:io
  =/  method=@t  method.request.req
  ?.  &(authenticated.req =(src our))
    %+  send-simple:http-res:io  eyre-id
    ?.  =('GET' method)  (plain 403 'Forbidden')
    =/  back=@t  (crip (en-urlt:html (trip url.request.req)))
    [[307 ['location' (cat 3 '/~/login?redirect=' back)]~] ~]
  =/  sub=path  (slag 2 site:(parse-url:http-utils url.request.req))
  ?:  &(=('GET' method) ?=(~ sub))
    (home eyre-id here)
  ?:  &(=('GET' method) ?=([%edit *] sub))
    (edit eyre-id here t.sub)
  ?:  &(=('POST' method) ?=([%save ~] sub))
    (save eyre-id here body.request.req)
  ?:  &(=('POST' method) ?=([%delete ~] sub))
    (delete eyre-id here body.request.req)
  (send-simple:http-res:io eyre-id (plain 404 'Not found'))
::  +home: a blank editor at a fresh address, above the list
::
++  home
  |=  [eyre-id=@ta here=rail:tarball]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  items=(list item:ui)  bind:m  (list-pastes here)
  ;<  eny=@uvJ  bind:m  get-entropy:io
  %^  send-page  eyre-id  200
  (page:ui [& (suggest:pt eny) '' 'text'] ~ ~ items)
::  +edit: one paste's editor, saying whether its page is live
::
++  edit
  |=  [eyre-id=@ta here=rail:tarball dir=path]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  got=(unit paste:pt)  bind:m  (read-paste here dir)
  ?~  got
    (send-simple:http-res:io eyre-id (plain 404 'No paste at this address'))
  ;<  pages=eyre-pages:nexus  bind:m  ledger
  ;<  items=(list item:ui)  bind:m  (list-pastes here)
  %^  send-page  eyre-id  200
  (page:ui [| (url:pt dir) (source:pt u.got) -.u.got] ~ `(owns pages dir) items)
::  +save: check the form, write the grub, and send the browser to its
::  editor. the paste's own fiber publishes; the redirect is a later
::  event, so the editor it lands on shows whether that worked.
::
++  save
  |=  [eyre-id=@ta here=rail:tarball body=(unit octs)]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  =/  args=(map @t @t)  (malt (parse-body:kv:html-utils body))
  =/  =form:ui
    :*  =('1' (~(gut by args) 'new' ''))
        (~(gut by args) 'path' '')
        (unix:pt (~(gut by args) 'text' ''))
        (~(gut by args) 'kind' 'text')
    ==
  =/  dir=(unit path)  (parse-path:pt path.form)
  ?~  dir
    %:  refuse  eyre-id  here  400  form
      'Addresses are / or segments of a-z, 0-9, -, _ and ~, as in /notes/today.'
    ==
  ?:  =('' text.form)
    (refuse eyre-id here 400 form 'There is nothing to save.')
  =/  =road:tarball  (nex-road:io here [%& (weld /pastes u.dir) %'index.paste'])
  ;<  taken=?  bind:m  (peek-exists:io road)
  ?:  &(new.form taken)
    %:  refuse  eyre-id  here  409  form
      (cat 3 'A paste already lives at ' (url:pt u.dir))
    ==
  ;<  ~  bind:m  (ensure-fold:io (nex-road:io here [%| /pastes]) (layout u.dir))
  ;<  ~  bind:m  (over:io road [[/ %paste] (make:pt kind.form text.form)])
  (redirect eyre-id (edit-url:ui u.dir))
::  +refuse: the editor again, holding what the user sent, with why it
::  was not saved
::
++  refuse
  |=  [eyre-id=@ta here=rail:tarball code=@ud =form:ui why=@t]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  items=(list item:ui)  bind:m  (list-pastes here)
  %^  send-page  eyre-id  code
  (page:ui form `why ?:(new.form ~ `|) items)
::  +delete: cull the paste, then each directory above it that is left
::  empty, up to /pastes. the cull clears its page.
::
++  delete
  |=  [eyre-id=@ta here=rail:tarball body=(unit octs)]
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  =/  args=(map @t @t)  (malt (parse-body:kv:html-utils body))
  =/  dir=(unit path)  (parse-path:pt (~(gut by args) 'path' ''))
  ?~  dir
    (send-simple:http-res:io eyre-id (plain 400 'Bad address'))
  ;<  ~  bind:m  (cull:io (nex-road:io here [%& (weld /pastes u.dir) %'index.paste']))
  =/  left=path  u.dir
  |-
  ?~  left  (redirect eyre-id '/grubbery/paste')
  =/  fold=road:tarball  (nex-road:io here [%| (weld /pastes left)])
  ;<  =view:nexus  bind:m  (peek-shallow:io fold ~)
  ?.  ?&  ?=([%ball *] view)
          =(~ dir.ball.view)
          =(0 (count-files:io view))
      ==
    (redirect eyre-id '/grubbery/paste')
  ;<  ~  bind:m  (cull:io fold)
  $(left `path`(snip `(list @ta)`left))
::  +list-pastes: every paste under /pastes, newest first, with whether
::  eyre serves it
::
++  list-pastes
  |=  here=rail:tarball
  =/  m  (fiber:fiber:nexus ,(list item:ui))
  ^-  form:m
  ;<  =view:nexus  bind:m  (peek:io (nex-road:io here [%| /pastes]) ~)
  ;<  pages=eyre-pages:nexus  bind:m  ledger
  ?.  ?=([%ball *] view)  (pure:m ~)
  %-  pure:m
  %+  sort  (collect ball.view wave.view / pages)
  |=([a=item:ui b=item:ui] (gth when.a when.b))
::  +collect: the pastes in a ball of /pastes, the wave giving each one's
::  last write
::
++  collect
  |=  [=ball:tarball =wave:nexus dir=path pages=eyre-pages:nexus]
  ^-  (list item:ui)
  =/  kids=(list [@ta ball:tarball])  ~(tap by dir.ball)
  =/  out=(list item:ui)  (found fil.ball fil.wave dir pages)
  |-  ^-  (list item:ui)
  ?~  kids  out
  =/  next=wave:nexus  (fall (~(get by dir.wave) -.i.kids) [~ ~])
  %=  $
    kids  t.kids
    out   (weld (collect +.i.kids next (snoc dir -.i.kids) pages) out)
  ==
::  +found: the paste in one directory of /pastes, if it holds a good one.
::  a paste that fails its mark is left out.
::
++  found
  |=  $:  lum=(unit lump:tarball)
          cas=(unit [fold=cass:clay file=(map @ta cass:clay)])
          dir=path
          pages=eyre-pages:nexus
      ==
  ^-  (list item:ui)
  ?~  lum  ~
  =/  got  (~(get by contents.u.lum) %'index.paste')
  ?~  got  ~
  =/  =reus:tarball  q.sang.u.got
  ::  ?= on the whole value: testing -.reus alone fuses through tang
  ?.  ?=([%& *] reus)  ~
  =/  =paste:pt  !<(paste:pt p.reus)
  =/  when=@da
    ?~  cas  *@da
    da:(~(gut by file.u.cas) %'index.paste' *cass:clay)
  [[dir (title:pt paste dir) -.paste when (owns pages dir)] ~]
::  +read-paste: the paste stored in .dir, if there is a good one
::
++  read-paste
  |=  [here=rail:tarball dir=path]
  =/  m  (fiber:fiber:nexus ,(unit paste:pt))
  ^-  form:m
  ;<  =view:nexus  bind:m
    (peek:io (nex-road:io here [%& (weld /pastes dir) %'index.paste']) ~)
  ?.  ?=([%file *] view)  (pure:m ~)
  =/  =reus:tarball  q.sang.view
  ?.  ?=([%& *] reus)  (pure:m ~)
  (pure:m `!<(paste:pt p.reus))
::  +ledger: which grub owns each page in eyre's cache. empty before the
::  first page is cached, and while the app waits for its grant.
::
++  ledger
  =/  m  (fiber:fiber:nexus ,eyre-pages:nexus)
  ^-  form:m
  ;<  got=(unit view:nexus)  bind:m
    (peek-soft:io [%& %& /sys/eyre %'main.eyre_pages'] ~)
  ?.  ?=([~ %file *] got)  (pure:m ~)
  =/  =reus:tarball  q.sang.u.got
  ?.  ?=([%& *] reus)  (pure:m ~)
  (pure:m !<(eyre-pages:nexus p.reus))
::  +owns: does the paste stored in .dir own its url? the ledger names
::  owners by absolute rail, which ends in /pastes/<dir>/index.paste.
::
++  owns
  |=  [pages=eyre-pages:nexus dir=path]
  ^-  ?
  =/  got  (~(get by pages) (url:pt dir))
  ?~  got  |
  =/  want=path  (weld /pastes dir)
  ?&  =(%'index.paste' name.owner.u.got)
      =((flop want) (scag (lent want) (flop path.owner.u.got)))
  ==
::  +layout: the bole of empty directories down to .dir, for +ensure-fold
::
++  layout
  |=  dir=path
  ^-  bole:tarball
  ?~  dir  empty-dir:loader
  (dir:loader [i.dir $(dir t.dir)]~)
::  +plain: a short plain-text answer
::
++  plain
  |=  [code=@ud msg=@t]
  ^-  simple-payload:http
  [[code ['content-type' 'text/plain; charset=utf-8']~] `(as-octs:mimes:html msg)]
::  +send-page: answer with an html page
::
++  send-page
  |=  [eyre-id=@ta code=@ud doc=@t]
  %+  send-simple:http-res:io  eyre-id
  [[code ['content-type' 'text/html; charset=utf-8']~] `(as-octs:mimes:html doc)]
::  +redirect: send the browser on with a 303, so a reload does not post again
::
++  redirect
  |=  [eyre-id=@ta to=@t]
  %+  send-simple:http-res:io  eyre-id
  [[303 ['location' to]~] ~]
--
