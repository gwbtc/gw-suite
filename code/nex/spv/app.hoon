::  spv nexus: what this ship is willing to believe about the chain.
::
::
::  @esplora fetches. This decides. The split matters: esplora is the
::  stranger we ask, and nothing it says is checked there -- here a
::  header is parsed, hashed, tested against the target in its own
::  nBits, and refused unless it links to the one below it. A provider
::  cannot forge that without doing the work.
::
::  It holds NO network road. Everything it knows arrives by asking
::  @esplora the way any app does, which is the whole argument for the
::  ask protocol: a component can be the authority on what is true
::  without being allowed to talk to anyone.
::
::    config.json   {network, lookback} -- which chain, and how far
::                  back the checkpoint sits from the tip
::    chain.spv-chain
::                  the verified headers, per network
::    status.json   the same thing a reader can get at without the mark
::    sync.sig      the loop that follows the chain
::
::  What it cannot do: notice a transaction the provider never mentions.
::  SPV never could. It turns "believe everything" into "can only be
::  lied to by omission", which is the upgrade on offer.
::
::  the verifier and the types it reasons with
::
/<  spv  /lib/bitcoin-spv.hoon      ::  parse, hash and check a header against its target
/<  bsv  /lib/sur/bitcoin-spv.hoon  ::  its types -- the verified chain, a header
/<  wt   /lib/wallet-types.hoon     ::  the network type
::  the chain service it learns from, never trusting the answer
::
/<  esp  /lib/wallet/esplora.hoon   ::  how to ask @esplora
::  its tools, reachable over mcp
::
/<  tools   /lib/tools.hoon   ::  the tools framework
/&  bundle  /lib/spv-bundle/  ::  the tools themselves
::  the status page
::
/<  ui-html  ./index.html  ::  the page
/<  ui-js    ./app.js      ::  what it does
/<  ui-css   ./style.css   ::  how it looks
/<  ui-icon  ./icon.svg    ::  the tile icon
::  the json this nexus ships - the name it answers to, its tile, the chain
::  it starts following, and the roads it asks for. Each is the file beside it.
::
/&  link-mime    ./link.json    ::  the name it answers to, for /sys/link
/&  tile-mime    ./tile.json    ::  its launcher tile
/&  config-mime  ./config.json  ::  which chain to follow, and how far back
/&  weir-mime    ./weir.json    ::  the roads it asks for, and why
=,  bsv
=,  wt
=<  ^-  nexus:nexus
    |%
    ++  on-load
      |=  =ball:tarball
      ^-  bole:tarball
      %+  spin:loader  ball
      :~  (manifest:loader 0)
          ::  following the chain: config says which, the loop seats
          ::  verified headers, status.json is what a reader can see
          ::
          [%fall %& [/ %'config.json'] [[/ %json] (as-json:loader config-mime)]]  ::  which chain, and how deep the checkpoint sits
          [%over %& [/ %'sync.sig'] [[/ %sig] ~]]                          ::  the loop that follows the chain
          [%fall %& [/ %'chain.spv_chain'] [[/spv %chain] *(map network spv-chain)]]  ::  the verified headers, per network
          [%fall %& [/ %'status.json'] [[/ %json] [%o ~]]]                ::  the chain, readable without the mark
          ::  answering "is this in a block I verified?": dispatch opens a
          ::  query, the verifier answers it, the manager keeps the answer
          ::
          [%over %& [/ %'main.sig'] [[/ %sig] ~]]                          ::  dispatch: takes the pokes that open a query
          [%fall %| /queries empty-dir:loader]                            ::  one transient fiber per in-flight verification, evaporates when answered
          [%over %& [/ %'responses.sig'] [[/ %sig] ~]]                    ::  the manager: materializes each verdict as an inert answer
          [%fall %| /responses empty-dir:loader]                          ::  the verdict per query id, inert, read by the caller
          ::  the status page, and its name and tile in the launcher
          ::
          [%over %& [/ %'index.html'] [[/ %mime] ui-html]]                ::  the page
          [%over %& [/ %'app.js'] [[/ %mime] ui-js]]                      ::  what it does
          [%over %& [/ %'style.css'] [[/ %mime] ui-css]]                  ::  how it looks
          [%over %& [/ %'icon.svg'] [[/ %mime] ui-icon]]                  ::  the tile icon
          [%over %& [/ %'tile.json'] [[/ %json] (as-json:loader tile-mime)]]  ::  its launcher tile
          [%over %& [/ %'link.json'] [[/ %json] (as-json:loader link-mime)]]  ::  the name it answers to, for /sys/link
          [%over %& [/ %'web.sig'] [[/ %sig] ~]]                          ::  the page's http binding
          [%fall %| /requests empty-dir:loader]                          ::  one fiber per inbound http request
          ::  its tools, reachable over mcp the way the wallet's are:
          ::  call_tool with path=/apps/<app>/tools
          ::
          [%over %| /tools (seed-tools:tools bundle)]                     ::  the tools, seeded from the bundle
          ::  the roads it asks for, and what the shell granted. grant.json
          ::  is %stay, not %fall: a reload keeps only what the bole lists,
          ::  so listing it preserves the grant -- drop the row and the
          ::  sync reads "not granted" after every reload for ever
          ::
          [%over %& [/ %'weir.json'] [[/ %json] (as-json:loader weir-mime)]]  ::  the roads it asks for, and why
          [%stay %& [/ %'grant.json']]                                   ::  what the shell wrote on approval
      ==
    ::
    ++  on-file
      |=  [=rail:tarball =blot:tarball]
      ^-  spool:fiber:nexus
      |=  =prod:fiber:nexus
      =/  m  (fiber:fiber:nexus ,~)
      ^-  process:fiber:nexus
      =/  fc  ~(. fc [rail blot])   ::  the on-file core, bound to this grub
      ?+    rail  stay:m
        ::  dispatch: a poke {id, req} opens a query under queries/, which
        ::  verifies it and hands the verdict to responses.sig. A
        ::  {op: 'reset'} poke discards the chain instead of opening one.
        ::
          [~ %'main.sig']
        |-
        ;<  act=(unit action)  bind:m  take-action
        ?~  act  $
        ?-    -.u.act
          ::  reset: forget the chain and build it again. Not a convenience
          ::  -- when what counts as verified changes, every conclusion
          ::  drawn under the old rule is void, and keeping it would claim
          ::  work that was never done.
          ::
            %reset
          ;<  ~  bind:m  (discard-chain:fc 'chain discarded, syncing again')
          $
          :: handle the request as a grub under queries/
          ::
            %query
          =/  =road:tarball  (cord-to-road:tarball (crip "./queries/{(trip id.u.act)}.json"))
          =/  content=json  (pairs:enjs:format ~[['id' s+id.u.act] ['req' req.u.act]])
          ;<  ~  bind:m  (make:io road |+[[[/ %json] content] ~])
          $
        ==
        ::  answer one query and hand the verdict to responses.sig, then
        ::  evaporate -- the manager keeps the answer, not this fiber
        ::
          [[%queries ~] @]
        :: extract the id and request this grub holds
        ::
        ;<  own=json  bind:m  (get-state-as:io ,json)
        =/  id=@t  (~(gut-string jo:json-utils own) 'id' '')
        =/  req=json  (~(gut-object jo:json-utils own) 'req' [%o ~])
        =/  q=(unit question)  (parse-question req)
        :: handle bad question
        ::
        ?~  q
          (deliver-response:fc id req [%.n 'not a question I know' ~])
        :: handle known questions
        ::
        ?-  -.u.q
            %verify
          ;<  =verdict  bind:m  (verify-tx:fc txid.u.q)
          (deliver-response:fc id req verdict)
        ==
          ::  the manager: take each verdict a query hands off and materialize
          ::  it as responses/<id> -- inert, the caller reads it
          ::
          [~ %'responses.sig']
        |-
        ;<  [=from:fiber:nexus =sage:tarball]  bind:m  take-poke-from:io
        :: ignore non-json
        ::
        ?.  =([/ %json] p.sage)  ~&(>>> [%spv-responses-bad-poke mark=p.sage from=from] $)
        =/  ans=(unit answer)  (parse-answer !<(json q.sage))
        ?~  ans  ~&(>>> "%spv-responses: verdict malformed" $) :: ignore malformed
        :: get timestamp to inform the response
        ::
        ;<  now=@da  bind:m  get-time:io
        :: materialize the result as responses/<id>.json
        ::
        =/  =road:tarball  (cord-to-road:tarball (crip "./responses/{(trip id.u.ans)}.json"))
        ;<  ~  bind:m  (over:io road [[/ %json] (response-json u.ans now)])
        $
        ::  bind the url and direct inbound HTTP requests to be handled in requests/
        ::
          [~ %'web.sig']
        ;<  ~  bind:m  (bind-http-self:io [~ /grubbery/spv])
        http-dispatch:io
        ::  one inbound http request, served: refuse it unless it is from us,
        ::  then route on the path -- an /api endpoint, or a file otherwise
        ::
          [[%requests ~] @]
        ;<  [src=@p req=inbound-request:eyre]  bind:m
          (get-state-as:io ,[src=@p inbound-request:eyre])
        ;<  our=@p  bind:m  get-our:io
        ?.  =(src our)
          (reply name.rail 403 'Forbidden')
        =/  [site=path args=quay:eyre]  (parse-url:http-utils url.request.req)
        =/  suffix=path  (slag (lent `path`/grubbery/spv) site)
        ?+    suffix  (serve-file:fc name.rail ?~(suffix 'index.html' i.suffix))
            [%api %config ~]   (config:fc name.rail req)
            [%api %headers ~]  (headers:fc name.rail args)
            [%api %status ~]   (status:fc name.rail)
        ==
        ::  follow the chain: each pass finds where we are, asks @esplora for
        ::  the next batch, verifies and seats what links, and backs off when
        ::  it cannot proceed -- a gap in a chain is not a chain
        ::
          [~ %'sync.sig']
        |-
        ::  orient: which chain we follow, and the headers we hold for it
        ::
        ;<  conf=json  bind:m  (read-json (walk:fc [%& / %'config.json']))
        =/  net=network  (net-of (~(gut-string jo:json-utils conf) 'network' ''))
        ;<  chains=(map network spv-chain)  bind:m  (read-chain (walk:fc [%& / %'chain.spv_chain']))
        =/  c=spv-chain  (fall (~(get by chains) net) *spv-chain)
        ::  reach the chain service and read its tip
        ::
        ;<  where=(unit path)  bind:m  esplora-base:fc
        ?~  where
          ;<  ~  bind:m  (stall:fc net 'waiting for @esplora to be granted' ~m1)
          $
        ;<  tip=(unit @ud)  bind:m  (ask-tip u.where net)
        ?~  tip
          ;<  ~  bind:m  (stall:fc net 'cannot reach the chain service' ~m1)
          $
        ::  anchor: on the first run, plant the checkpoint `lookback` below the
        ::  tip -- the oldest block this ship will ever vouch for
        ::
        ?:  =(0 checkpoint-height.c)
          =/  lookback=@ud  (~(gut-number jo:json-utils conf) 'lookback' %ud 1.008)
          ;<  planted=(each spv-chain @t)  bind:m  (plant-checkpoint u.where net c u.tip lookback)
          ?:  ?=(%| -.planted)
            ;<  ~  bind:m  (stall:fc net p.planted ~m1)
            $
          ;<  ~  bind:m  (save-chain:fc net chains p.planted)
          $
        ::  advance: rest if we hold up to the tip, else seat the next batch
        ::
        =/  have=@ud  (highest c)
        ?:  (gte have u.tip)
          ;<  ~  bind:m  (mark:fc net have u.tip)
          ;<  ~  bind:m  (sleep:io ~m5)
          $
        ;<  seated=(each spv-chain @t)  bind:m  (fetch-and-seat u.where net c have u.tip)
        ?:  ?=(%| -.seated)
          ;<  ~  bind:m  (stall:fc net p.seated ~m5)
          $
        ;<  ~  bind:m  (save-chain:fc net chains p.seated)
        ;<  ~  bind:m  (mark:fc net (highest p.seated) u.tip)
        ;<  ~  bind:m  (sleep:io ~s1)
        $
      ==
    --
|%
::  +plant-checkpoint: the oldest block this ship will vouch for -- `lookback`
::  below the tip. Reads its hash from @esplora; every header verified later
::  must chain back to it. Returns the seeded chain, or why it could not.
::
++  plant-checkpoint
  |=  [where=path =network c=spv-chain tip=@ud lookback=@ud]
  =/  m  (fiber:fiber:nexus ,(each spv-chain @t))
  ^-  form:m
  =/  start=@ud  ?:((gth tip lookback) (sub tip lookback) 0)
  ;<  seed=(unit @t)  bind:m  (ask-hash where network start)
  ?~  seed  (pure:m |+'cannot read the checkpoint block')
  (pure:m &+c(checkpoint-height start, checkpoint-hash `@uvI`(rash u.seed hex)))
::  +fetch-and-seat: ask @esplora for the next batch above `have`, verify and
::  seat the ones that link. Returns the extended chain, or why it could not.
::  A batch that fails to verify stops the sync rather than skipping -- a gap
::  in a chain is not a chain.
::
++  fetch-and-seat
  |=  [where=path =network c=spv-chain have=@ud tip=@ud]
  =/  m  (fiber:fiber:nexus ,(each spv-chain @t))
  ^-  form:m
  =/  want=@ud  (min tip (add have 10))
  ;<  rows=(list json)  bind:m  (ask-blocks where network want)
  ?~  rows  (pure:m |+'the chain service returned no blocks')
  ::  a batch with nothing above what we hold is not an advance. Seating
  ::  it saves the chain unchanged and comes back in a second, so it says
  ::  so and waits like any other failure to move.
  =/  above=(list json)  (ascending-above rows have)
  ?~  above
    (pure:m |+(crip "asked for {(a-co:co want)}, got nothing above {(a-co:co have)}"))
  (pure:m (seat-all c above))
::  +seat-all: verify and add a batch, in order. The first one that
::  does not check stops the batch and says why.
::
++  seat-all
  |=  [c=spv-chain rows=(list json)]
  ^-  (each spv-chain @t)
  ?~  rows  &+c
  =/  j=json  i.rows
  =/  height=@ud  (~(gut-number jo:json-utils j) 'height' %ud 0)
  =/  hed=(unit block-header:spv)
    %:  header-from-fields:spv
      height
      (~(gut-string jo:json-utils j) 'id' '')
      (~(gut-number jo:json-utils j) 'version' %ud 0)
      (~(gut-string jo:json-utils j) 'previousblockhash' '')
      (~(gut-string jo:json-utils j) 'merkle_root' '')
      (~(gut-number jo:json-utils j) 'timestamp' %ud 0)
      (~(gut-number jo:json-utils j) 'bits' %ud 0)
      (~(gut-number jo:json-utils j) 'nonce' %ud 0)
    ==
  ?~  hed
    |+(crip "block {(a-co:co height)}: fields do not hash to the id given for them")
  ::  and the numbers we read out of those bytes have to be the numbers
  ::  the provider said they were. Two independent answers that must
  ::  agree, which is the check that catches a byte-order mistake on
  ::  the first block instead of never: a wrong `bits` does not break
  ::  anything visibly, it just quietly makes proof of work meaningless.
  =/  said-bits=@ud  (~(gut-number jo:json-utils j) 'bits' %ud 0)
  =/  said-time=@ud  (~(gut-number jo:json-utils j) 'timestamp' %ud 0)
  =/  said-nonce=@ud  (~(gut-number jo:json-utils j) 'nonce' %ud 0)
  ?.  =(said-bits `@ud`bits.u.hed)
    |+(crip "block {(a-co:co height)}: we read difficulty {(a-co:co `@ud`bits.u.hed)} where the chain service says {(a-co:co said-bits)}")
  ?.  =(said-time timestamp.u.hed)
    |+(crip "block {(a-co:co height)}: we read timestamp {(a-co:co timestamp.u.hed)} where the chain service says {(a-co:co said-time)}")
  ?.  =(said-nonce nonce.u.hed)
    |+(crip "block {(a-co:co height)}: we read nonce {(a-co:co nonce.u.hed)} where the chain service says {(a-co:co said-nonce)}")
  ::  proof of work, against the target the header itself declares
  =/  [checked=block-header:spv pow=? work=@ud]
    (validate-header-with-hash:spv u.hed `@ux`computed-hash.u.hed)
  ?.  pow
    |+(crip "block {(a-co:co height)}: proof of work does not meet its own target")
  ::  and it has to attach to what we already believe
  =/  [ok=? parent=(unit block-header:spv)]
    (validate-chain-connection:spv checked headers.c checkpoint-hash.c)
  ?.  ok
    |+(crip "block {(a-co:co height)}: does not link to the chain below it")
  =/  final=block-header:spv
    checked(cumulative-work (calculate-cumulative-work:spv parent work))
  $(c c(headers (add-header-to-chain:spv final parent headers.c)), rows t.rows)
::  $action: what a poke asks main.sig to do -- open a query, or discard the
::  chain. On a query the caller names the id, so it can hold the
::  responses/<id> road and watch for the answer before the grub exists.
::
+$  action
  $%  [%reset ~]
      [%query id=@t req=json]
  ==
::  +parse-action: a poke's json as the action it asks for. ~ when it names no
::  id or no request, the only thing we can see is wrong from here. A 'reset'
::  op is the discard; anything else opens a query.
::
++  parse-action
  |=  jon=json
  ^-  (unit action)
  =/  id=@t  (~(gut-string jo:json-utils jon) 'id' '')
  =/  req=(unit json)  (~(get-field jo:json-utils jon) 'req')
  ?:  |(=('' id) ?=(~ req))
    ~
  ?:  =('reset' (~(gut-string jo:json-utils u.req) 'op' ''))
    `[%reset ~]
  `[%query id u.req]
::  +take-action: the next action a poke asks for, or ~ for a poke that is not
::  one -- the wrong mark, or json with no id or request. A rejected poke is
::  logged and skipped, never answered.
::
++  take-action
  =/  m  (fiber:fiber:nexus ,(unit action))
  ^-  form:m
  ;<  [=from:fiber:nexus =sage:tarball]  bind:m  take-poke-from:io
  ?.  =([/ %json] p.sage)
    ~&  >>>  [%spv-unrecognized-poke mark=p.sage from=from]
    (pure:m ~)
  =/  act=(unit action)  (parse-action !<(json q.sage))
  ?~  act
    ~&  >>>  "%spv: poke missing id or req"
    (pure:m ~)
  (pure:m act)
::  $question: what a caller can ask of the verified chain. Verification --
::  is this txid in a block we verified? -- is the first; others (a tx's
::  confirmation depth, a header at a height) answer off the same chain.
::
+$  question
  $%  [%verify txid=@t]
  ==
::  +parse-question: a query's req as the question it asks, named by its op, or
::  ~ for an op we do not answer.
::
++  parse-question
  |=  req=json
  ^-  (unit question)
  ?+    (~(gut-string jo:json-utils req) 'op' '')  ~
      %verify
    `[%verify (~(gut-string jo:json-utils req) 'txid' '')]
  ==
::  $verdict: what the verifier concludes about a transaction -- whether it
::  sits in a block this ship verified, why, and at what height if known.
::
+$  verdict  [verified=? why=@t height=(unit @ud)]
::  +fc: the on-file fibers that reach a grub off their own case, so they
::  need to know where they run. Its sample is `here`, the nexus-relative
::  rail; +walk turns a lane into a road from here, the ups being the depth
::  of here -- so the road is right wherever the fiber runs.
::
++  fc
  |_  [here=rail:tarball =blot:tarball]
  ::  +walk: a road from here to a nexus-relative lane.
  ::
  ++  walk
    |=  =lane:tarball
    ^-  road:tarball
    [%| (lent path.here) lane]
  ::  +discard-chain: forget the chain and say so. Writes the empty chain and
  ::  a 'reset' status; the sync picks it up and rebuilds from the checkpoint.
  ::
  ++  discard-chain
    |=  why=@t
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  ~  bind:m
      %+  put:io  (walk [%& / %'chain.spv_chain'])
      [[/spv %chain] *(map network spv-chain)]
    ;<  now=@da  bind:m  get-time:io
    %+  put:io  (walk [%& / %'status.json'])
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  ['state' s+'reset']
        ['why' s+why]
        ['at' s+(scot %da now)]
    ==
  ::  +verify-tx: is this transaction really in the chain?
  ::
  ::  Ask @esplora for the merkle branch, then check it against a header WE
  ::  verified -- not against anything the provider says about the block. If
  ::  the branch folds up to the merkle root of our own header at that
  ::  height, the transaction is in a block that cost real work to make. If
  ::  we do not hold a header at that height, we say so rather than guessing:
  ::  outside the verified span is not the same as false.
  ::
  ++  verify-tx
    |=  txid=@t
    =/  m  (fiber:fiber:nexus ,verdict)
    ^-  form:m
    ?:  =('' txid)  (pure:m [%.n 'no txid given' ~])
    ;<  conf=json  bind:m  (read-json (walk [%& / %'config.json']))
    =/  net=network  (net-of (~(gut-string jo:json-utils conf) 'network' ''))
    ;<  where=(unit path)  bind:m  esplora-base
    ?~  where  (pure:m [%.n 'no road to the chain service' ~])
    ;<  proof=json  bind:m  (ask-body u.where (merkle:question:esp net txid))
    ?.  ?=([%o *] proof)  (pure:m [%.n 'the chain service has no proof for it' ~])
    =/  height=@ud  (~(gut-number jo:json-utils proof) 'block_height' %ud 0)
    =/  pos=@ud  (~(gut-number jo:json-utils proof) 'pos' %ud 0)
    =/  branch=(list @t)
      =/  br=(unit json)  (~(get-field jo:json-utils proof) 'merkle')
      ?.  ?=([~ %a *] br)  ~
      (murn p.u.br |=(j=json ?:(?=([%s *] j) `p.j ~)))
    ;<  chains=(map network spv-chain)  bind:m  (read-chain (walk [%& / %'chain.spv_chain']))
    =/  c=spv-chain  (fall (~(get by chains) net) *spv-chain)
    =/  mine=(unit block-header)  (header-at c height)
    ?~  mine
      (pure:m [%.n (crip "block {(a-co:co height)} is outside the span this ship has verified") `height])
    =/  root=@t  (to-cord:hxb:bcu:spv [32 `@ux`merkle-root.u.mine])
    ?.  (verify-merkle-proof:spv txid branch pos root)
      (pure:m [%.n 'the merkle branch does not fold to our header' `height])
    (pure:m [%.y 'in a block this ship verified' `height])
  ::  +deliver-response: poke the verdict to responses.sig, which
  ::  materializes and saves it.
  ::
  ++  deliver-response
    |=  [id=@t req=json =verdict]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    %+  poke:io  (walk [%& / %'responses.sig'])
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  ['id' s+id]
        ['request' req]
        ['verified' b+verified.verdict]
        ['why' s+why.verdict]
        ['height' ?~(height.verdict ~ (numb:enjs:format u.height.verdict))]
    ==
  ::  +serve-file: one of our own mime grubs as the http response, or a 404.
  ::
  ++  serve-file
    |=  [eyre-id=@ta filename=@ta]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  v=view:nexus  bind:m  (peek:io (walk [%& / filename]) `[/ %mime])
    ?.  ?=([%file *] v)  (reply eyre-id 404 'Not found')
    =/  =mime  !<(mime (need-vase:tarball sang.v))
    (send-simple:http-res:io eyre-id (mime-response:http-utils mime))
  ::  +config: POST /api/config -- change which chain to follow and how far
  ::  back. Both settings invalidate the chain: a different network is a
  ::  different chain, a different lookback a different claim about how far
  ::  back we vouch -- so saving discards the chain rather than keeping
  ::  headers gathered under another rule.
  ::
  ++  config
    |=  [eyre-id=@ta =inbound-request:eyre]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?.  =('POST' method.request.inbound-request)  (reply eyre-id 405 'POST only')
    =/  body=(unit json)
      ?~  body.request.inbound-request  ~
      (de:json:html q.u.body.request.inbound-request)
    ?~  body  (reply eyre-id 400 'json body required')
    ;<  cur=json  bind:m  (read-json (walk [%& / %'config.json']))
    =/  net=@t
      =/  g=@t  (~(gut-string jo:json-utils u.body) 'network' '')
      ?:(=('' g) (~(gut-string jo:json-utils cur) 'network' '') g)
    =/  look=@ud
      (~(gut-number jo:json-utils u.body) 'lookback' %ud (~(gut-number jo:json-utils cur) 'lookback' %ud 1.008))
    ;<  ~  bind:m
      %+  put:io  (walk [%& / %'config.json'])
      :-  [/ %json]
      %-  pairs:enjs:format
      :~  ['network' s+(scot %tas (net-of net))]
          ['lookback' (numb:enjs:format look)]
      ==
    ;<  ~  bind:m  (discard-chain 'settings changed, chain discarded')
    (send-json eyre-id (pairs:enjs:format ~[['ok' b+%.y]]))
  ::  +headers: GET /api/headers?page= -- the verified chain, newest first,
  ::  25 to a page. Every row is a header this ship hashed and tested; the
  ::  pow column is the whole reason the list exists.
  ::
  ++  headers
    |=  [eyre-id=@ta args=quay:eyre]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  page=@ud
      =/  p  (get-key:kv:html-utils 'page' args)
      ?~(p 0 (fall (rush u.p dem) 0))
    ;<  conf=json  bind:m  (read-json (walk [%& / %'config.json']))
    =/  net=network  (net-of (~(gut-string jo:json-utils conf) 'network' ''))
    ;<  chains=(map network spv-chain)  bind:m  (read-chain (walk [%& / %'chain.spv_chain']))
    =/  c=spv-chain  (fall (~(get by chains) net) *spv-chain)
    %+  send-json  eyre-id
    %-  pairs:enjs:format
    :~  ['page' (numb:enjs:format page)]
        ['per' (numb:enjs:format 25)]
        ['total' (numb:enjs:format ~(wyt by headers.c))]
        ['headers' a+(header-page c page)]
    ==
  ::  +status: GET /api/status -- config, sync status, and chain summary.
  ::
  ++  status
    |=  eyre-id=@ta
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  conf=json  bind:m  (read-json (walk [%& / %'config.json']))
    ;<  st=json  bind:m  (read-json (walk [%& / %'status.json']))
    ;<  chains=(map network spv-chain)  bind:m  (read-chain (walk [%& / %'chain.spv_chain']))
    =/  net=network  (net-of (~(gut-string jo:json-utils conf) 'network' ''))
    =/  c=spv-chain  (fall (~(get by chains) net) *spv-chain)
    %+  send-json  eyre-id
    %-  pairs:enjs:format
    :~  ['config' conf]
        ['status' st]
        ['headers' (numb:enjs:format ~(wyt by headers.c))]
        ['checkpoint' (numb:enjs:format checkpoint-height.c)]
    ==
  ::  +esplora-base: the @esplora root the grant resolved, or ~ if ungranted.
  ::
  ++  esplora-base
    =/  m  (fiber:fiber:nexus ,(unit path))
    ^-  form:m
    (alias:esp (walk [%& / %'grant.json']) 'esplora')
  ::  +save-chain: write the verified chain back, the given network updated.
  ::
  ++  save-chain
    |=  [=network chains=(map network spv-chain) c=spv-chain]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    (put:io (walk [%& / %'chain.spv_chain']) [[/spv %chain] (~(put by chains) network c)])
  ::  +note, +mark, +stall: status.json, how a reader learns where the sync is
  ::  without holding the chain mark. +note says it is stalled and why; +mark
  ::  says how far it has reached; +stall notes a reason and waits to retry.
  ::
  ++  note
    |=  [=network why=@t]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  now=@da  bind:m  get-time:io
    %+  put:io  (walk [%& / %'status.json'])
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  ['network' s+(scot %tas network)]
        ['state' s+'stalled']
        ['why' s+why]
        ['at' s+(scot %da now)]
    ==
  ++  mark
    |=  [=network have=@ud tip=@ud]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  now=@da  bind:m  get-time:io
    %+  put:io  (walk [%& / %'status.json'])
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  ['network' s+(scot %tas network)]
        ['state' s+?:((gte have tip) 'synced' 'syncing')]
        ['height' (numb:enjs:format have)]
        ['tip' (numb:enjs:format tip)]
        ['behind' (numb:enjs:format ?:((gth tip have) (sub tip have) 0))]
        ['at' s+(scot %da now)]
    ==
  ++  stall
    |=  [=network why=@t dly=@dr]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  ~  bind:m  (note network why)
    (sleep:io dly)
  --
::  $answer: what a query fiber hands off -- the id, the request it answered,
::  and the verdict.
::
+$  answer  [id=@t req=json =verdict]
::  +parse-answer: a query fiber's poke as the answer it carries. ~ when it
::  names no id.
::
++  parse-answer
  |=  jon=json
  ^-  (unit answer)
  =/  id=@t  (~(gut-string jo:json-utils jon) 'id' '')
  ?:  =('' id)  ~
  =/  height=(unit @ud)
    =/  h=(unit json)  (~(get-field jo:json-utils jon) 'height')
    ?~  h  ~
    ?.  ?=([%n *] u.h)  ~
    (rush p.u.h dem)
  =/  =verdict
    :+  (~(gut-bool jo:json-utils jon) 'verified' %.n)
      (~(gut-string jo:json-utils jon) 'why' '')
    height
  `[id (~(gut-object jo:json-utils jon) 'request' [%o ~]) verdict]
::  +response-json: the verdict as the inert answer the caller reads, with
::  the request it answers and the time it was materialized.
::
++  response-json
  |=  [=answer now=@da]
  ^-  json
  =/  v  verdict.answer
  %-  pairs:enjs:format
  :~  ['status' s+'done']
      ['request' req.answer]
      ['ok' b+%.y]
      ['verified' b+verified.v]
      ['why' s+why.v]
      ['height' ?~(height.v ~ (numb:enjs:format u.height.v))]
      ['at' s+(scot %da now)]
  ==
::  +header-page: one page of the chain, newest first.
::
::  Sorted by height descending and sliced, which is enough for a few
::  thousand headers and honest about being so: a chain that grows past
::  that wants an index, not a bigger scan.
::
++  header-page
  |=  [c=spv-chain page=@ud]
  ^-  (list json)
  =/  all=(list block-header)
    %+  sort  (turn ~(tap by headers.c) |=([* h=block-header] h))
    |=([a=block-header b=block-header] (gth height.a height.b))
  =/  skip=@ud  (mul page 25)
  %+  turn  (scag 25 (slag skip all))
  |=  h=block-header
  ^-  json
  %-  pairs:enjs:format
  :~  ['height' (numb:enjs:format height.h)]
      ['hash' s+(to-cord:hxb:bcu:spv [32 `@ux`computed-hash.h])]
      ['prev' s+(to-cord:hxb:bcu:spv [32 `@ux`prev-hash.h])]
      ['merkle' s+(to-cord:hxb:bcu:spv [32 `@ux`merkle-root.h])]
      ['timestamp' (numb:enjs:format timestamp.h)]
      ['bits' (numb:enjs:format bits.h)]
      ['nonce' (numb:enjs:format nonce.h)]
      ['work' (numb:enjs:format cumulative-work.h)]
      ::  the column the whole page exists for
      ['pow' b+verified-pow.h]
  ==
::  +header-at: our verified header at a height, if we hold one
::
++  header-at
  |=  [c=spv-chain height=@ud]
  ^-  (unit block-header)
  =/  hs  ~(tap by headers.c)
  |-  ^-  (unit block-header)
  ?~  hs  ~
  ?:  =(height height.q.i.hs)  `q.i.hs
  $(hs t.hs)
::  +ascending-above: a block listing comes back newest first and
::  contiguous, so flipping it is the sort. Drops anything at or below
::  what we already hold, which is how a batch overlapping our tip is
::  absorbed without seating a header twice.
::
++  ascending-above
  |=  [rows=(list json) have=@ud]
  ^-  (list json)
  =/  asc=(list json)  (flop rows)
  |-  ^-  (list json)
  ?~  asc  ~
  ?:  (gth (~(gut-number jo:json-utils i.asc) 'height' %ud 0) have)
    [i.asc $(asc t.asc)]
  $(asc t.asc)
::  +highest: the top of what we hold, or the checkpoint
::
++  highest
  |=  c=spv-chain
  ^-  @ud
  ::  folded by hand over the map: the wet gates (turn, roll) infer a
  ::  non-empty list here, and an empty chain is the normal first case
  =/  hs  ~(tap by headers.c)
  |-  ^-  @ud
  ?~  hs  checkpoint-height.c
  =/  rest=@ud  $(hs t.hs)
  =/  h=@ud  height.q.i.hs
  ?:((gth h rest) h rest)
::  Asking @esplora. Four shapes of question, one road out.
::
++  ask-body
  |=  [base=path q=json]
  =/  m  (fiber:fiber:nexus ,json)
  ^-  form:m
  ;<  ans=(each (map @t json) @tas)  bind:m  (ask:esp base q)
  ?:  ?=(%| -.ans)  (pure:m ~)
  ?.  =(`[%b %.y] (~(get by p.ans) 'ok'))  (pure:m ~)
  (pure:m (fall (~(get by p.ans) 'body') ~))
::
++  ask-tip
  |=  [base=path =network]
  =/  m  (fiber:fiber:nexus ,(unit @ud))
  ^-  form:m
  ;<  got=json  bind:m  (ask-body base (tip:question:esp network))
  ?.  ?=([%n *] got)  (pure:m ~)
  (pure:m (rush p.got dem))
::
++  ask-hash
  |=  [base=path =network height=@ud]
  =/  m  (fiber:fiber:nexus ,(unit @t))
  ^-  form:m
  ;<  got=json  bind:m
    (ask-body base (block-at:question:esp network (crip (a-co:co height))))
  ?.  ?=([%s *] got)  (pure:m ~)
  (pure:m `p.got)
::
++  ask-blocks
  |=  [base=path =network height=@ud]
  =/  m  (fiber:fiber:nexus ,(list json))
  ^-  form:m
  ;<  got=json  bind:m
    (ask-body base (blocks:question:esp network (crip (a-co:co height))))
  ?.  ?=([%a *] got)  (pure:m ~)
  (pure:m p.got)
::
::  Reading and writing our own grubs.
::
++  read-json
  |=  =road:tarball
  =/  m  (fiber:fiber:nexus ,json)
  ^-  form:m
  ;<  got=(unit json)  bind:m  (peek-as:io road ,json)
  (pure:m (fall got [%o ~]))
::
++  read-chain
  |=  =road:tarball
  =/  m  (fiber:fiber:nexus ,(map network spv-chain))
  ^-  form:m
  ;<  v=view:nexus  bind:m  (peek:io road ~)
  ?.  ?=([%file *] v)  (pure:m ~)
  ?:  (is-boom:tarball sang.v)  (pure:m ~)
  =/  res=(each (map network spv-chain) tang)
    (mule |.(!<((map network spv-chain) (need-vase:tarball sang.v))))
  (pure:m ?:(?=(%& -.res) p.res ~))
::
++  net-of
  |=  t=@t
  ^-  network
  ?+  t  %main
    %main  %main
    %testnet3  %testnet3
    %testnet4  %testnet4
    %signet  %signet
    %regtest  %regtest
  ==
::  +reply: a status code and a short text as the http response.
::
++  reply
  |=  [eyre-id=@ta code=@ud msg=@t]
  (send-simple:http-res:io eyre-id [[code ~] `(as-octs:mimes:html msg)])
::  +send-json: a json body as a 200 response.
::
++  send-json
  |=  [eyre-id=@ta jon=json]
  =/  bod=octs  (as-octs:mimes:html (en:json:html jon))
  (send-simple:http-res:io eyre-id [[200 ['content-type' 'application/json'] ~] `bod])
--
