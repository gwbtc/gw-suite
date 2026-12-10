::  esplora nexus: a bitcoin block-explorer client.
::
::  A caller asks this nexus for the chain; it queries one provider and keeps
::  the answer beside the id the caller chose. It holds /sys/iris and the
::  provider urls, so callers do not reach the internet themselves.
::
::  Three roles, all inside this nexus:
::
::    main.sig       dispatch: a poke {id, req} opens a transient grub under
::                   queries/ -- one in-flight request, one fiber -- then
::                   main.sig is free for the next poke.
::    queries/<id>   the request fiber: parse the request, put it to the
::                   provider, poke the answer to responses.sig, then
::                   evaporate. NOT gained, so a finished query leaves
::                   nothing behind -- no accumulation to re-clam on a bang.
::    responses.sig  the manager: materialize each answer as responses/<id>,
::                   an inert grub the caller reads. Cleanup lives here.
::
::  A request is json: an op and the arguments it needs. The full set is the
::  +request type in the esp lib; a few shapes:
::
::    {"op": "address", "network": "main", "address": "bc1..."}
::    {"op": "price"}
::    {"op": "broadcast", "network": "main", "tx": "<hex>"}
::
::  An answer is the request kept beside its outcome, so neither the caller
::  nor the status page is left with a result it cannot attribute:
::
::    responses/<id>.json  {"status": "done", "request": {...}, "ok": true,
::                          "code": 200, "error": "", "body": <the provider>,
::                          "at": "~2026..."}
::
::  A caller keeps responses/<id>.json FIRST, before it exists, then pokes
::  main.sig {"id": ..., "req": {...}}, and reads on news. Keeping before the
::  grub exists: a keep taken out after can miss the very news it waits for.
::  The caller never culls -- the answer is esplora's to materialize and
::  esplora's to reap.
::
::  The answer is a read, not a poke back: esplora writes it into its own
::  grub and the caller subscribes, so esplora needs no outbound grant to
::  each caller. The query fiber's poke to responses.sig is esplora to
::  esplora, so it needs none either.
::
::  Nobody but this nexus speaks to the provider; which provider lives in
::  config.json: {"<network>": "<base url>"}.
::
::  Helper libraries - the chain types, the provider, and serving the page.
::
/<  wt          /lib/wallet-types.hoon    ::  the shapes a chain answer comes back in
/<  esp         /lib/wallet/esplora.hoon  ::  which provider answers, and how to ask it
::  the status page - its assets. The page reads this nexus's state through
::  the kernel's peek api; this nexus only hands it the files.
::
/<  ui-html  ./index.html  ::  the status page
/<  ui-js    ./app.js      ::  what it does
/<  ui-css   ./style.css   ::  how it looks
/<  ui-icon  ./icon.svg    ::  its tile icon
::  the json this nexus ships - the name it answers to, its tile, the roads
::  it asks for, and the log it starts empty. Each is the file beside it.
::
/&  link-mime      ./link.json      ::  the name it answers to, for /sys/link
/&  tile-mime      ./tile.json      ::  its launcher tile
/&  weir-mime      ./weir.json      ::  the roads it asks for, and why
/&  activity-mime  ./activity.json  ::  the log it starts empty
=,  wt
::
=<  ^-  nexus:nexus
    |%
    ++  on-load
      |=  =ball:tarball
      ^-  bole:tarball
      %+  spin:loader  ball
      :~  (manifest:loader 0)
          ::  the request -> response machine: a poke opens a request under
          ::  queries/, a fiber answers it and evaporates, the manager keeps
          ::  the answer under responses/
          ::
          [%over %& [/ %'main.sig'] [[/ %sig] ~]]                    ::  dispatch: takes the pokes that open a request
          [%fall %| /queries empty-dir:loader]                       ::  one transient fiber per in-flight request, evaporates when answered
          [%over %& [/ %'responses.sig'] [[/ %sig] ~]]               ::  the manager: materializes answers, reaps old ones
          [%fall %| /responses empty-dir:loader]                     ::  the answer per request id, inert, read by the caller
          ::  who it asks: the esp defaults, overridden by config
          ::
          [%over %& [/ %'defaults.json'] [[/ %json] defaults:esp]]   ::  the default provider per network
          [%fall %& [/ %'config.json'] [[/ %json] init:esp]]         ::  the overrides: which provider, per network
          ::  the status page: its assets, its tile and name, its http serving
          ::
          [%over %& [/ %'index.html'] [[/ %mime] ui-html]]           ::  the page
          [%over %& [/ %'app.js'] [[/ %mime] ui-js]]                 ::  what it does
          [%over %& [/ %'style.css'] [[/ %mime] ui-css]]             ::  how it looks
          [%over %& [/ %'icon.svg'] [[/ %mime] ui-icon]]             ::  the tile icon
          [%over %& [/ %'tile.json'] [[/ %json] (as-json:loader tile-mime)]]  ::  its launcher tile
          [%over %& [/ %'link.json'] [[/ %json] (as-json:loader link-mime)]]  ::  the name it answers to, for /sys/link
          [%over %& [/ %'web.sig'] [[/ %sig] ~]]                     ::  the page's http binding
          [%fall %| /requests empty-dir:loader]                      ::  one fiber per inbound http request
          ::  observability: a feed of answered requests, written by the manager
          ::  and read by the page -- load-bearing for neither
          ::
          [%fall %& [/ %'activity.json'] [[/ %json] (as-json:loader activity-mime)]]  ::  newest first, capped at 200
          ::  permissions: the roads it asks for, and what the user has granted
          ::
          [%over %& [/ %'weir.json'] [[/ %json] (as-json:loader weir-mime)]]  ::  the roads it asks for, and why
          [%stay %& [/ %'grant.json']]                               ::  what the user has granted
      ==
    ::
    ++  on-file
      |=  [=rail:tarball =blot:tarball]
      ^-  spool:fiber:nexus
      |=  =prod:fiber:nexus
      =/  m  (fiber:fiber:nexus ,~)
      ^-  process:fiber:nexus
      =/  fc  ~(. fc [rail blot])   :: the on-file core, bound to this grub
      ?+    rail  stay:m
        ::  dispatch: a poke {id, req} opens a grub under queries/ which handles the request
        ::            and saves the response in responses/
        ::
          [~ %'main.sig']
        |-
        ;<  q=(unit query)  bind:m  take-query :: parse input as a request
        ?~  q  $                               :: ignore non-requests
        :: handle the request as a grub under queries/
        ::
        =/  =road:tarball  (cord-to-road:tarball (crip "./queries/{(trip id.u.q)}.json"))
        =/  content=json  (pairs:enjs:format ~[['id' s+id.u.q] ['req' req.u.q]])
        ;<  ~  bind:m  (make:io road |+[[[/ %json] content] ~])
        $
        ::  a process for handling a request; responses are past to responses.sig to be saved
        ::
          [[%queries ~] @]
        :: extract the id and request this grub holds
        ::
        ;<  own=json  bind:m  (get-state-as:io ,json)
        =/  id=@t  (~(dug jo:json-utils own) /id so:dejs:format '')
        =/  req-json=json  (~(gut jo:json-utils own) /req [%o ~])
        =/  req=(unit request:esp)  (parse:esp req-json)
        :: handle bad request
        ::
        ?~  req
          (deliver-response:fc id req-json %.n 0 'bad request' ~)
        :: the provider's outcome:
        ::  ok:   did it answer
        ::  code: the HTTP status code (e.g. 200, 404)
        ::  err:  any error
        ::  body: response content
        ::
        ;<  [ok=? code=@ud err=@t body=(unit json)]  bind:m  (query-provider:fc u.req)
        :: hand the outcome to responses.sig to materialize and save
        ::
        (deliver-response:fc id req-json ok code err body)
        ::  responses/<id>: an answer, for exactly as long as it takes to
        ::  hand over. Writing it is the news its caller is waiting on, and
        ::  that news carries what it held -- pinned until the caller reads
        ::  it -- so there is nothing left to keep. A fiber that finishes
        ::  saves its grub for the watchers and then deletes it, which is
        ::  the whole of this one's work.
        ::
          [[%responses ~] @]
        (pure:m ~)
        ::  the manager: take each result a query hands off and materialize
        ::  it as responses/<id>, which delivers itself and goes
        ::
          [~ %'responses.sig']
        ::
        ::  TODO: reap responses past a configurable age (responses-ttl in
        ::        config.json), opportunistically here on each new result.
        ::        Needs a way to enumerate responses/ (an index threaded
        ::        through this loop, or a dir read) so they do not grow
        ::        without bound.
        |-
        ;<  [=from:fiber:nexus =sage:tarball]  bind:m  take-poke-from:io
        :: ignore non-json
        ::
        ?.  =([/ %json] p.sage)  ~&(>>> [%esplora-responses-bad-poke mark=p.sage from=from] $)
        =/  ans=(unit answer)  (parse-answer !<(json q.sage))
        ?~  ans  ~&(>>> "%esplora-responses: response malformed" $) :: ignore malformed
        :: get timestamp to inform the response and the activity log
        ::
        ;<  now=@da  bind:m  get-time:io
        :: materialize the result as responses/<id>.json
        ::
        =/  =road:tarball  (cord-to-road:tarball (crip "./responses/{(trip id.u.ans)}.json"))
        ;<  ~  bind:m  (over:io road [[/ %json] (response-json u.ans now)])
        :: append to a simple activity log visible in the frontend for convenience
        ::
        ;<  ~  bind:m  (append-activity:fc (activity-entry u.ans now))
        $
        ::  bind the url and direct inbound HTTP requests to be handled in requests/
        ::
          [~ %'web.sig']
        ;<  ~  bind:m  (bind-http-self:io [~ /grubbery/esplora])
        http-dispatch:io
        ::  one request to it, served
        ::
          [[%requests ~] @]
        :: extract relevent request data
        ::
        =/  eyre-id=@ta  name.rail
        ;<  [src=@p req=inbound-request:eyre]  bind:m  (get-state-as:io ,[src=@p inbound-request:eyre])
        ;<  our=@p  bind:m  get-our:io
        ::  forbidden if not us
        ::
        ?.  =(src our)
          (send-simple:http-res:io eyre-id [[403 ~] `(as-octs:mimes:html 'Forbidden')])
        :: parse file name out of url
        :: TODO: this approach to file-reading is strongly deprecated and should be refactored
        ::       to go through the kernel HTTP API
        ::
        =/  [site=path *]  (parse-url:http-utils url.request.req)
        =/  suffix=path  (slag (lent `path`/grubbery/esplora) site)
        =/  file=@ta  ?~(suffix 'index.html' i.suffix)
        :: peek for the named file converted to mime data
        ::
        ;<  v=view:nexus  bind:m  (peek:io (walk:fc [%& / file]) `[/ %mime])
        :: if the result is not a file, respond with a 'Not found'
        ::
        ?.  ?=([%file *] v)
          (send-simple:http-res:io eyre-id [[404 ~] `(as-octs:mimes:html 'Not found')])
        :: if the result is a file, respond with the mime data
        ::
        %+  send-simple:http-res:io
          eyre-id
        %-  mime-response:http-utils
        !<(mime (need-vase:tarball sang.v))
      ==
    --
|%
::  the dispatch side -- a poke opens a request, one transient grub per.
::
::  $query: what a poke opens -- the id the caller chose, and the request to
::  put to the provider.
::
+$  query  [id=@t req=json]
::  +take-query: the next request a poke opens, or ~ for a poke that is not
::  one -- the wrong mark, or json with no id or request. A rejected poke is
::  logged and skipped, never answered.
::
++  take-query
  =/  m  (fiber:fiber:nexus ,(unit query))
  ^-  form:m
  ;<  [=from:fiber:nexus =sage:tarball]  bind:m  take-poke-from:io
  ?.  =([/ %json] p.sage)
    ~&  >>>  [%esplora-unrecognized-poke mark=p.sage from=from]
    (pure:m ~)
  =/  q=(unit query)  (parse-query !<(json q.sage))
  ?~  q
    ~&  >>>  "%esplora: poke missing id or req"
    (pure:m ~)
  (pure:m q)
::  +parse-query: a poke's json as the request it opens. ~ when it names no
::  id or no request, the only thing wrong with it we can see from here.
::
++  parse-query
  |=  jon=json
  ^-  (unit query)
  =/  id=@t  (~(dug jo:json-utils jon) /id so:dejs:format '')
  =/  req=(unit json)  (~(get jo:json-utils jon) /req)
  ?:  |(=('' id) ?=(~ req))
    ~
  `[id u.req]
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
  ::  +deliver-response: poke the answer to responses.sig, which materializes
  ::  and saves it.
  ::
  ++  deliver-response
    |=  [id=@t req=json ok=? code=@ud err=@t body=(unit json)]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    %+  poke:io
      (walk [%& / %'responses.sig'])
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  ['id' s+id]
        ['request' req]
        ['ok' b+ok]
        ['code' (numb:enjs:format code)]
        ['error' s+err]
        ['body' (fall body ~)]
    ==
  ::  +query-provider: run one request against the provider and return its
  ::  outcome. The only place this nexus reaches past the ship -- it reads
  ::  which provider config names, builds the HTTP call, puts it over iris,
  ::  and reduces the one response to four fields:
  ::
  ::    ok    did the provider answer with a status the caller can trust (<300)
  ::    code  the HTTP status it answered with, 0 if it never answered
  ::    err   what went wrong when nothing usable came back, '' otherwise
  ::    body  the answer -- parsed json, the raw text if it did not parse,
  ::          or ~ when there was no body
  ::
  ++  query-provider
    |=  req=request:esp
    =/  m  (fiber:fiber:nexus ,[ok=? code=@ud err=@t body=(unit json)])
    ^-  form:m
    ;<  conf=json  bind:m  (read:esp (walk [%& / %'config.json']))  :: which provider, per network
    ;<  ~  bind:m  (send-request:io (to-http:esp conf req))         :: the one call out past the ship
    ;<  resp=client-response:iris  bind:m  take-client-response:io  :: its single response
    (pure:m (response-outcome resp))                                :: reduced to the four fields above
  ::  +append-activity: one line per answered request, newest first,
  ::  capped at 200.
  ::
  ++  append-activity
    |=  =entry
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  =road:tarball  (walk [%& / %'activity.json'])
    ;<  cur=(unit json)  bind:m  (peek-as:io road ,json) :: current activity.json
    ::  prepend the new entry to what the log holds, newest first, capped at 200
    ::
    %+  over:io  road
    :-  [/ %json]
    %-  pairs:enjs:format
    :~  :-   'entries'
        :-  %a
        %+  scag  200                         :: keep 200 latest
        ^-  (list json)
        :-  (entry-json entry)                :: the new entry, at the front
        ?~  cur  ~                            :: no log yet, empty list
        %+  ~(dug jo:json-utils u.cur)        :: grab and parse content of "entries" with fallback
          /entries
        [(ar:dejs:format same:dejs:format) ~] :: parse as a list of json or fallback to empty
    ==
  --
::  +response-outcome: an iris response as the answer fields. A response that
::  never finished, or finished with no body, is still an answer -- ok and
::  code say what happened. Json when the body parses, the raw text when it
::  does not: a broadcast answers with a bare txid, an error with a sentence.
::
++  response-outcome
  |=  resp=client-response:iris
  ^-  [ok=? code=@ud err=@t body=(unit json)]
  ?.  ?=(%finished -.resp)
    [%.n 0 'no answer' ~]
  =/  code=@ud  status-code.response-header.resp
  =/  ok=?  (lth code 300) :: 200s are ok
  ?~  full-file.resp
    [ok code '' ~]
  =/  raw=@t  q.data.u.full-file.resp
  [ok code '' `(fall (de:json:html raw) s+raw)]
::  the manager side -- the answer materialized, the log kept, old ones reaped.
::
::  $answer: what a query fiber hands off -- the id, the request it answered,
::  and the outcome.
::
+$  answer
  $:  id=@t
      req=json
      ok=?
      code=@ud
      err=@t
      body=(unit json)
  ==
::  +parse-answer: a query fiber's poke as the answer it carries. ~ when it
::  names no id.
::
++  parse-answer
  |=  jon=json
  ^-  (unit answer)
  =/  id=@t  (~(dug jo:json-utils jon) /id so:dejs:format '')
  ?:  =('' id)  ~
  :-  ~
  :*  id
      (~(gut jo:json-utils jon) /request [%o ~])
      (~(dug jo:json-utils jon) /ok bo:dejs:format %.n)
      (~(dug jo:json-utils jon) /code ni:dejs:format 0)
      (~(dug jo:json-utils jon) /error so:dejs:format '')
      (~(get jo:json-utils jon) /body)
  ==
::  +response-json: the answer, with the request it answers kept in it, and
::  the time it was materialized.
::
++  response-json
  |=  [=answer now=@da]
  ^-  json
  %-  pairs:enjs:format
  :~  ['status' s+'done']
      ['request' req.answer]
      ['ok' b+ok.answer]
      ['code' (numb:enjs:format code.answer)]
      ['error' s+err.answer]
      ['body' (fall body.answer ~)]
      ['at' s+(scot %da now)]
  ==
::  $entry: one line of the activity log -- an answered request reduced to
::  what the page shows: the op, the network, the outcome, and when.
::
+$  entry
  $:  op=@t
      network=@t
      ok=?
      code=@ud
      err=@t
      at=@da
  ==
::  +activity-entry: an answered request as a log entry.
::
++  activity-entry
  |=  [=answer now=@da]
  ^-  entry
  :*  (~(gut-string jo:json-utils req.answer) 'op' '')
      (~(gut-string jo:json-utils req.answer) 'network' '')
      ok.answer
      code.answer
      err.answer
      now
  ==
::  +entry-json: a log entry as json, for writing to the log.
::
++  entry-json
  |=  =entry
  ^-  json
  %-  pairs:enjs:format
  :~  ['op' s+op.entry]
      ['network' s+network.entry]
      ['ok' b+ok.entry]
      ['code' (numb:enjs:format code.entry)]
      ['error' s+err.entry]
      ['at' s+(scot %da at.entry)]
  ==
--
