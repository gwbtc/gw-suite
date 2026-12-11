/<  tools  /lib/tools.hoon
/<  bcl    /lib/sur/node/client.hoon
/<  cbf    /lib/wallet/compact-filters.hoon
::  wallet-filter-probe: one compact filter, from this ship's light client
::
::  The light client serves a block's filter only to a subscriber, so the
::  road to it is a gall subscription grubbery materializes: ask grubbery
::  to watch /block-filter/height/<n> and the fact lands as a grub under
::  /sys/gall/subs.
::
::  Order matters twice. The poke comes first, because grubbery makes the
::  lane on that poke, and following a lane whose directory is absent
::  gets no bond. Then each turn of the loop reads the lane before it
::  waits on it: a height asked for before already holds its filter, and
::  that write is long past, so there is no news still to come.
::
::  A filter the client does not hold is fetched from a peer, which takes
::  as long as that peer does and may never arrive, so the wait is bounded
::  and a tick that brings nothing just costs a turn.
::
=,  bcl
::  +read-update: the update inside a materialized gall fact.
::
::    grubbery stores the fact as a page -- [mark noun] -- so the mark is
::    part of what is saved and the update is the tail. Clamming the whole
::    noun fails on the mark, which reads as "nothing here yet" and sends
::    a reader back to waiting for news that already came.
::
=/  read-update
  |=  non=*
  ^-  (each bitcoin-client-update tang)
  ?@  non  |+~[leaf+"fact is an atom, not a page"]
  (mule |.(;;(bitcoin-client-update +.non)))
^-  tool:tools
|%
++  name  'wallet_filter_probe'
++  description
  ^~  %-  crip
  ;:  weld
    "Fetch one BIP158 compact block filter from this ship's bitcoin "
    "light client, by block height, and report what it holds."
  ==
++  parameters
  ^-  (map @t parameter-def:tools)
  %-  malt
  :~  ['height' [%string 'Block height to fetch the filter for']]
  ==
++  required  ~['height']
++  handler
  ^-  tool-handler:tools
  =/  m  (fiber:fiber:nexus ,tool-result:tools)
  ^-  form:m
  ;<  st=tool-state:tools  bind:m  (get-state-as:io ,tool-state:tools)
  =/  raw=(unit @t)  (get-string:~(. jo:json-utils [%o args.st]) 'height')
  ?~  raw  (pure:m [%error 'Missing required parameter: height'])
  =/  parsed=(unit @ud)  (rush u.raw dem)
  ?~  parsed  (pure:m [%error 'height must be a decimal number'])
  =/  het=@ud  u.parsed
  ;<  our=@p  bind:m  get-our:io
  =/  sub=path  /block-filter/height/[(scot %ud het)]
  =/  dir=path
    (weld /sys/gall/subs/[(scot %p our)]/bitcoin-client sub)
  =/  =road:tarball  [%& %& dir %data]
  ;<  err=(unit tang)  bind:m
    %+  gall-poke-or-nack:io  %grubbery
    [%gall-watch [our %bitcoin-client sub]]
  ?^  err  (pure:m [%error 'grubbery refused the watch'])
  ::  read before following: the filter for a height asked for before is
  ::  already there, and following first waits on a bond for a lane that
  ::  has nothing left to say.
  ;<  first=view:nexus  bind:m  (peek:io road ~)
  =/  early=(each bitcoin-client-update tang)
    ?.  ?=([%file *] first)  |+~
    (read-update q:(need-vase:tarball sang.first))
  ?:  ?=(%& -.early)
    ?.  ?=(%block-filter-by-height -.p.early)
      (pure:m [%error (crip "answered {<-.p.early>}, not a filter")])
    =/  fil=filter:cbf  filter.p.p.early
    =/  [n=@ux gcs=bits:cbf]  (parse-filter:cbf fil)
    %-  pure:m
    :-  %text
    %-  crip
    %-  of-wall:format
    :~  "height:   {(a-co:co het)}"
        "filter:   {(a-co:co wid.fil)} bytes"
        "elements: {(a-co:co `@ud`n)}"
        "gcs bits: {(a-co:co wid.gcs)}"
    ==
  ;<  *  bind:m  (keep:io /filter-probe road ~)
  =/  left=@ud  20
  |-
  ;<  have=view:nexus  bind:m  (peek:io road ~)
  =/  got=(each bitcoin-client-update tang)
    ?.  ?=([%file *] have)  |+~
    (read-update q:(need-vase:tarball sang.have))
  ?:  ?=(%& -.got)
    ;<  ~  bind:m  (drop:io /filter-probe road)
    ?.  ?=(%block-filter-by-height -.p.got)
      (pure:m [%error (crip "light client answered {<-.p.got>}, not a filter")])
    =/  fil=filter:cbf  filter.p.p.got
    =/  [n=@ux gcs=bits:cbf]  (parse-filter:cbf fil)
    %-  pure:m
    :-  %text
    %-  crip
    %-  of-wall:format
    :~  "height:   {(a-co:co het)}"
        "filter:   {(a-co:co wid.fil)} bytes"
        "elements: {(a-co:co `@ud`n)}"
        "gcs bits: {(a-co:co wid.gcs)}"
    ==
  ?:  =(0 left)
    ;<  ~  bind:m  (drop:io /filter-probe road)
    (pure:m [%error (crip "no filter for height {(a-co:co het)} in time")])
  ;<  ~  bind:m  (sleep:io ~s3)
  $(left (dec left))
--
