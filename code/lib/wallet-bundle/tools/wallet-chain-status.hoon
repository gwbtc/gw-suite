/<  tools  /lib/tools.hoon
::  wallet-chain-status: what the light client on this ship believes
::
::  %bitcoin-client serves its state at /x/is-synced, /x/best-block and
::  /x/peers, each as a %bitcoin-client-update that grows to json. So the
::  three reads are scries, not subscriptions: there is nothing to wait
::  for and no deadline to carry.
::
::  A peer counts as live once its handshake is done. The light client
::  will only keep peers advertising NODE_COMPACT_FILTERS, so a live peer
::  that cannot serve filters is a seeding fault, and saying how many of
::  each separates "no peers" from "no useful peers".
::
^-  tool:tools
|%
++  name  'wallet_chain_status'
++  description
  ^~  %-  crip
  ;:  weld
    "Show what this ship's bitcoin light client believes: whether it is "
    "synced, the best block it has, and its live peers."
  ==
++  parameters
  ^-  (map @t parameter-def:tools)
  *(map @t parameter-def:tools)
++  required  *(list @t)
++  handler
  ^-  tool-handler:tools
  =/  m  (fiber:fiber:nexus ,tool-result:tools)
  ^-  form:m
  ;<  syn=json  bind:m  (typed-scry:io json %json /gx/bitcoin-client/is-synced/json)
  ;<  bes=json  bind:m  (typed-scry:io json %json /gx/bitcoin-client/best-block/json)
  ;<  per=json  bind:m  (typed-scry:io json %json /gx/bitcoin-client/peers/json)
  =/  jo  jo:json-utils
  =/  synced=?  (gut-bool:~(. jo syn) 'is-synced' %.n)
  =/  blk  ~(. jo (gut-object:~(. jo bes) 'best-block' *json))
  =/  height=@ud  `@ud`(gut-number:blk 'block-height' %ud 0)
  =/  hash=@t     (gut-string:blk 'block-hash' '')
  =/  peers=(list json)
    (gut-array:~(. jo (gut-object:~(. jo per) 'peers' *json)) 'peers' ~)
  =/  live=@ud
    %+  roll  peers
    |=  [p=json n=@ud]
    =/  inf  ~(. jo (gut-object:~(. jo p) 'info' *json))
    ?.((gut-bool:inf 'handshake-done' %.n) n +(n))
  =/  filters=@ud
    %+  roll  peers
    |=  [p=json n=@ud]
    =/  inf  ~(. jo (gut-object:~(. jo p) 'info' *json))
    ?.  (gut-bool:inf 'handshake-done' %.n)  n
    =/  svc  ~(. jo (gut-object:inf 'services' *json))
    ?.((gut-bool:svc 'node-compact-filters' %.n) n +(n))
  %-  pure:m
  :-  %text
  %-  crip
  %-  of-wall:format
  :~  "synced:  {?:(synced "yes" "no")}"
      "height:  {(a-co:co height)}"
      "block:   {(trip hash)}"
      "peers:   {(a-co:co live)} live of {(a-co:co (lent peers))}, {(a-co:co filters)} serving filters"
  ==
--
