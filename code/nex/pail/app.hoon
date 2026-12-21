::  pail nexus: files stored as grubs, served as an S3 bucket at /pail
::  and as a web app at /grubbery/pail.
::
::  each file is a grub under /objects, its S3 key the path below. its
::  fiber puts it in eyre's cache at /pail/<key> when it is open, clears
::  it when it is not, and goes inert. so the kernel does the rest:
::
::    a write restarts the object's fiber, which publishes or clears
::    a cull clears every page the culled grub owns, a directory's too
::    a crash in one object bangs that object alone
::
::  any writer that leaves a valid [/pail %object] grub here publishes:
::  an S3 client, the web app, /grubbery/api, a tool.
::
::    objects/                the user's data; photos, videos, documents.
::                            a folder made as dir/ holds a ~dir marker
::    keys/<id>.json          one access key each: secret, prefix, rights
::    config.json             region, and which collections start public
::    app.css, app.js         the web app's style and behaviour
::    pdf.js, pdf-worker.js   mozilla's pdf.js, which draws a pdf's thumbnail
::    icon.svg                the tile icon
::    web.sig                 binds /pail, opening its subtree to the
::                            objects, and /grubbery/pail
::    requests/<eyre-id>      one fiber per request
::
::  /pail is the bucket. an open object's GET is answered from eyre's
::  cache with no event; everything else reaches a request fiber, which
::  checks the session cookie, a SigV4 header or a presigned query.
::
/<  pl  /lib/pail.hoon
/<  ui  /lib/pail-ui.hoon
::  the files this nexus ships, each the one beside it
::
/&  app-css    ./app.css    ::  the web app's style
/&  app-js     ./app.js     ::  uploads, deletes, moves, copying links
/&  pdf-js     ./pdf.js     ::  pdf.js, loaded by a page that lists a pdf
/&  pdf-work   ./pdf-worker.js  ::  the half of pdf.js that parses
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
          ::  the user's data; never drop this row
          ::
          :+  %fall  %|
          :-  /objects
          %-  dir:loader
          :~  [%photos marked-dir]
              [%videos marked-dir]
              [%documents marked-dir]
          ==
          [%fall %| /keys empty-dir:loader]                       ::  access keys
          [%fall %& [/ %'config.json'] [[/ %json] default-config:pl]]
          [%over %& [/ %'app.css'] [[/ %mime] app-css]]
          [%over %& [/ %'app.js'] [[/ %mime] app-js]]
          [%over %& [/ %'pdf.js'] [[/ %mime] pdf-js]]
          [%over %& [/ %'pdf-worker.js'] [[/ %mime] pdf-work]]
          [%over %& [/ %'icon.svg'] [[/ %mime] icon-svg]]
          [%over %& [/ %'web.sig'] [[/ %sig] ~]]                  ::  both bindings
          [%fall %| /requests empty-dir:loader]                   ::  one fiber per request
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
      ::  a folder's marker holds nothing to serve
      ::
          [[%objects *] %'~dir']
        stay:m
      ::
      ::  an object: publish if open, clear if not, then go inert. a key
      ::  with a . or .. segment has no url eyre will cache, so its reads
      ::  go to the handler.
      ::
          [[%objects *] @]
        ;<  =object:pl  bind:m  (get-state-as:io ,object:pl)
        =/  segs=(list @t)  (turn (snoc t.path.rail name.rail) de-name:pl)
        ?.  (cacheable:pl segs)  stay:m
        ;<  ~  bind:m
          %+  set-response-self:io  (object-url:pl segs)
          ?.  open.object  ~
          `[| %payload (object-page:pl object)]
        stay:m
      ::
      ::  the assets publish themselves under the app's route; they sit
      ::  beside web.sig, so the kernel lets them
      ::
          [~ ?(%'app.css' %'app.js' %'pdf.js' %'pdf-worker.js' %'icon.svg')]
        ;<  =mime  bind:m  (get-state-as:io ,mime)
        ;<  ~  bind:m
          %+  set-response-self:io
            (cat 3 '/grubbery/pail/' name.rail)
          `[| %payload (mime-response:http-utils mime)]
        stay:m
      ::
      ::  /pail opens its subtree, so each object may publish below it
      ::
          [~ %'web.sig']
        ;<  ~  bind:m  (bind-http-self-deep:io [~ /pail])
        ;<  ~  bind:m  (bind-http-self:io [~ /grubbery/pail])
        http-dispatch:io
      ::
          [[%requests ~] @]
        (serve rail)
      ==
    --
|%
::  +serve: answer one request: the bucket under /pail, the app under
::  /grubbery/pail
::
++  serve
  |=  here=rail:tarball
  =/  m  (fiber:fiber:nexus ,~)
  ^-  form:m
  ;<  [src=@p req=inbound-request:eyre]  bind:m
    (get-state-as:io ,[src=@p inbound-request:eyre])
  ;<  our=@p  bind:m  get-our:io
  ;<  now=@da  bind:m  get-time:io
  =/  r  ~(. rq [name.here here req &(authenticated.req =(src our)) now])
  =/  [pax=@t query=@t]  (split-url:pl url.request.req)
  =/  segs=(list @t)  (path-segs:pl pax)
  ?:  ?=([%grubbery %pail *] segs)
    (app:r t.t.segs)
  ?:  ?=([%pail *] segs)
    (s3:r pax (parse-query:pl query) t.segs)
  (give:r (plain 404 'Not found'))
::  +rq: one request, and everything that answers it
::
++  rq
  |_  [eyre-id=@ta here=rail:tarball req=inbound-request:eyre owner=? now=@da]
  ::  +heads: the request's headers
  ::
  ++  heads  header-list.request.req
  ::  +sent: the request's bytes, none as zero
  ::
  ++  sent
    ^-  [p=@ud q=@]
    ?~  body.request.req  [0 0]
    u.body.request.req
  ::  +road: a road from this request to a place in the nexus
  ::
  ++  road
    |=  =lane:tarball
    ^-  road:tarball
    (nex-road:io here lane)
  ::  +give: answer, which ends the request
  ::
  ++  give
    |=  pay=simple-payload:http
    (send-simple:http-res:io eyre-id pay)
  ::
  ::  the bucket
  ::
  ::  +s3: an S3 request. .rest is the path below /pail.
  ::
  ++  s3
    |=  [pax=@t query=(list [key=@t val=@t]) rest=(list @t)]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  method=@t  method.request.req
    =/  qm=(map @t @t)  (malt query)
    ?:  =('OPTIONS' method)  (give preflight)
    ;<  got=(each who:pl simple-payload:http)  bind:m  (authorize pax query)
    ?:  ?=(%| -.got)  (give p.got)
    ?:  |(?=(~ rest) =(~[''] rest))
      (bucket-op method qm p.got)
    (object-op method qm p.got (rap 3 (join '/' rest)))
  ::  +authorize: who sent this. a request with no S3 credentials is the
  ::  owner's when it carries the session cookie, else anonymous.
  ::
  ++  authorize
    |=  [pax=@t query=(list [key=@t val=@t])]
    =/  m  (fiber:fiber:nexus ,(each who:pl simple-payload:http))
    ^-  form:m
    =/  pre=(unit sig:pl)  (parse-presigned:pl query)
    =/  auth=(unit @t)  (get-header:pl 'authorization' heads)
    ?:  &(?=(~ pre) ?=(~ auth))
      (pure:m %& ?:(owner [%owner ~] [%anon ~]))
    =/  sig=(unit sig:pl)
      ?^  pre  pre
      =/  parsed=(unit sig:pl)  (parse-auth:pl (need auth))
      =/  when=(unit @t)  (get-header:pl 'x-amz-date' heads)
      ?:  |(?=(~ parsed) ?=(~ when))  ~
      `u.parsed(when u.when)
    ?~  sig
      (pure:m %| (s3-error 400 'AuthorizationHeaderMalformed' 'The authorization is malformed.'))
    ;<  acc=(unit access:pl)  bind:m  (read-access id.u.sig)
    ?~  acc
      (pure:m %| (s3-error 403 'InvalidAccessKeyId' 'The access key ID you provided does not exist in our records.'))
    =/  at=(unit @da)  (de-amz-date:pl when.u.sig)
    ?~  at
      (pure:m %| (s3-error 403 'AccessDenied' 'X-Amz-Date is malformed.'))
    =/  secs=@ud  (fall expires.u.sig 0)
    ?:  &(?=(^ pre) |((gth secs 604.800) (gth now (add u.at (mul ~s1 secs)))))
      (pure:m %| (s3-error 403 'AccessDenied' 'Request has expired.'))
    ?:  &(?=(~ pre) (gth ?:((gth now u.at) (sub now u.at) (sub u.at now)) ~m15))
      (pure:m %| (s3-error 403 'RequestTimeTooSkewed' 'The difference between the request time and the server time is too large.'))
    =/  payload=@t
      ?^  pre  'UNSIGNED-PAYLOAD'
      (fall (get-header:pl 'x-amz-content-sha256' heads) 'UNSIGNED-PAYLOAD')
    =/  =canonical:pl
      :*  method.request.req
          pax
          ?~(pre query (skip query |=([k=@t *] =('X-Amz-Signature' k))))
          (turn signed.u.sig |=(h=@t [h (header-value h)]))
          payload
      ==
    ?.  =(signature.u.sig (signature:pl secret.u.acc day.u.sig region.u.sig when.u.sig canonical))
      (pure:m %| (s3-error 403 'SignatureDoesNotMatch' 'The request signature we calculated does not match the signature you provided.'))
    ?.  |(!=(64 (met 3 payload)) =(payload (sha-hex:pl sent)))
      (pure:m %| (s3-error 400 'XAmzContentSHA256Mismatch' 'The x-amz-content-sha256 header does not match the body.'))
    (pure:m %& %key u.acc)
  ::  +header-value: a signed header's value. eyre drops content-length,
  ::  so it is rebuilt from the body.
  ::
  ++  header-value
    |=  name=@t
    ^-  @t
    =/  got=(unit @t)  (get-header:pl name heads)
    ?^  got  u.got
    ?.  =('content-length' name)  ''
    (crip (a-co:co p:sent))
  ::  +read-access: the access key with this id, if there is one
  ::
  ++  read-access
    |=  id=@t
    =/  m  (fiber:fiber:nexus ,(unit access:pl))
    ^-  form:m
    ?.  ((sane %ta) id)  (pure:m ~)
    ;<  got=(unit json)  bind:m  (peek-as:io (road [%& /keys (key-file id)]) ,json)
    ?~  got  (pure:m ~)
    (pure:m `(access-from-json id u.got))
  ::  +bucket-op: a request to the bucket itself
  ::
  ++  bucket-op
    |=  [method=@t qm=(map @t @t) =who:pl]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?:  ?=(%anon -.who)  (give denied)
    ?+    method  (give (s3-error 405 'MethodNotAllowed' 'The method is not allowed against this resource.'))
        %'HEAD'  (give [[200 ~[cors]] ~])
        %'PUT'   (give (s3-error 409 'BucketAlreadyOwnedByYou' 'You already own this bucket.'))
    ::
        %'GET'
      ?:  (~(has by qm) 'location')
        (give-xml 200 (xml:pl (root:pl 'LocationConstraint' ~)))
      ?:  (~(has by qm) 'uploads')  (give not-done)
      (list-objects qm who)
    ::
        %'POST'
      ?.  (~(has by qm) 'delete')  (give not-done)
      (delete-objects who)
    ==
  ::  +list-objects: ListObjects, version 1 or 2
  ::
  ++  list-objects
    |=  [qm=(map @t @t) =who:pl]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  v2=?  =(`'2' (~(get by qm) 'list-type'))
    =/  prefix=@t  (~(gut by qm) 'prefix' '')
    =/  delim=@t  (~(gut by qm) 'delimiter' '')
    =/  max=@ud
      (min 1.000 (fall (digits:pl (rip 3 (~(gut by qm) 'max-keys' '1000'))) 1.000))
    =/  after=@t
      ?.  v2  (~(gut by qm) 'marker' '')
      (~(gut by qm) 'continuation-token' (~(gut by qm) 'start-after' ''))
    ?.  (may who | prefix)  (give denied)
    ;<  all=(list entry:pl)  bind:m  all-entries
    %+  give-xml  200
    %:  list-xml:pl  v2  prefix  delim  after  max
      =(`'url' (~(get by qm) 'encoding-type'))
      (list-keys:pl all prefix delim after max)
    ==
  ::  +all-entries: every key in the store, sorted
  ::
  ++  all-entries
    =/  m  (fiber:fiber:nexus ,(list entry:pl))
    ^-  form:m
    ;<  =view:nexus  bind:m  (peek:io (road [%| /objects]) ~)
    ?.  ?=([%ball *] view)  (pure:m ~)
    %-  pure:m
    %+  sort  (entries ball.view wave.view ~)
    |=([a=entry:pl b=entry:pl] (aor key.a key.b))
  ::  +delete-objects: DeleteObjects, one key at a time
  ::
  ++  delete-objects
    |=  =who:pl
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  got=(unit [quiet=? keys=(list @t)])  (delete-keys:pl q:sent)
    ?~  got
      (give (s3-error 400 'MalformedXML' 'The XML you provided was not well-formed.'))
    ;<  results=(list manx)  bind:m  (delete-each who keys.u.got quiet.u.got ~)
    (give-xml 200 (xml:pl (root:pl 'DeleteResult' results)))
  ::  +delete-each: delete .keys in turn, saying how each went
  ::
  ++  delete-each
    |=  [=who:pl keys=(list @t) quiet=? out=(list manx)]
    =/  m  (fiber:fiber:nexus ,(list manx))
    ^-  form:m
    ?~  keys  (pure:m (flop out))
    =/  got=(unit [segs=(list @t) dir=?])  (split-key:pl i.keys)
    ;<  err=(unit simple-payload:http)  bind:m
      ?~  got  (pure:(fiber:fiber:nexus ,(unit simple-payload:http)) `(s3-error 400 'InvalidArgument' 'Bad key'))
      (remove who i.keys segs.u.got dir.u.got)
    =/  said=(list manx)
      ?^  err
        :~  %+  el:pl  'Error'
            :~  (tx:pl 'Key' i.keys)
                (tx:pl 'Code' ?:(?=(~ got) 'InvalidArgument' 'AccessDenied'))
            ==
        ==
      ?:  quiet  ~
      ~[(el:pl 'Deleted' ~[(tx:pl 'Key' i.keys)])]
    (delete-each who t.keys quiet (weld said out))
  ::
  ::  objects
  ::
  ::  +object-op: a request to one key
  ::
  ++  object-op
    |=  [method=@t qm=(map @t @t) =who:pl key=@t]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  got=(unit [segs=(list @t) dir=?])  (split-key:pl key)
    ?~  got
      (give (s3-error 400 'InvalidArgument' 'A key may not hold an empty segment.'))
    =*  segs  segs.u.got
    =*  dir  dir.u.got
    ?+    method  (give (s3-error 405 'MethodNotAllowed' 'The method is not allowed against this resource.'))
        %'HEAD'    (get-object who key segs dir |)
        %'POST'    (give not-done)
    ::
        %'GET'
      ?:  (~(has by qm) 'acl')  (get-acl who key segs)
      (get-object who key segs dir &)
    ::
        %'DELETE'
      ;<  err=(unit simple-payload:http)  bind:m  (remove who key segs dir)
      (give (fall err [[204 ~[cors]] ~]))
    ::
        %'PUT'
      ?:  (~(has by qm) 'acl')  (put-acl who key segs)
      ?:  (~(has by qm) 'partNumber')  (give not-done)
      =/  src=(unit @t)  (get-header:pl 'x-amz-copy-source' heads)
      ?^  src  (copy-object who key segs dir u.src)
      (put-object who key segs dir)
    ==
  ::  +get-object: GetObject, or HeadObject when .full is no. an open
  ::  object is anyone's to read.
  ::
  ++  get-object
    |=  [=who:pl key=@t segs=(list @t) dir=? full=?]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?:  dir
      ;<  is=?  bind:m  (marked segs)
      ?.  &(is (may who | key))  (give (no-such-key key))
      (give [[200 ~[['content-type' 'application/x-directory'] ['etag' empty-etag:pl] cors]] ~])
    ;<  got=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ::  a guest learns nothing of which private keys exist
    ?~  got  (give ?:(?=(%anon -.who) denied (no-such-key key)))
    =*  obj  obj.u.got
    ?.  |(open.obj (may who | key))  (give denied)
    =/  hed=header-list:http
      %+  weld  (object-headers:pl obj)
      ^-  header-list:http
      :-  ['last-modified' (http-date:pl when.u.got)]
      ?:  full  ~
      ~[['content-length' (crip (a-co:co p.data.obj))]]
    (give [[200 hed] ?:(full `data.obj ~)])
  ::  +put-object: PutObject. a key ending in / makes a directory.
  ::
  ++  put-object
    |=  [=who:pl key=@t segs=(list @t) dir=?]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?.  (may who & key)  (give denied)
    ;<  clash=?  bind:m  (clashes (key-names:pl segs) 1 dir)
    ?:  clash  (give clashed)
    ?:  dir
      ?.  =(0 p:sent)
        (give (s3-error 400 'InvalidArgument' 'A key ending in / names a directory and takes no bytes.'))
      =/  names=path  (key-names:pl segs)
      ;<  ~  bind:m  (ensure-fold:io (road [%| /objects]) (layout names))
      ;<  ~  bind:m  (over:io (road [%& (weld /objects names) marker]) [[/ %sig] ~])
      (give [[200 ~[['etag' empty-etag:pl] cors]] ~])
    ?:  (gth p:sent max-body:pl)
      (give (s3-error 400 'EntityTooLarge' 'Uploads above 8 MiB need multipart upload, which Pail does not do yet.'))
    =/  data=(unit octs)  unchunk
    ?~  data
      (give (s3-error 400 'IncompleteBody' 'The aws-chunked body did not parse.'))
    ;<  old=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ;<  open=?  bind:m  (choose-open segs ?~(old ~ `open.obj.u.old))
    =/  =object:pl
      [u.data (fall (get-header:pl 'content-type' heads) 'binary/octet-stream') request-meta open]
    ;<  ~  bind:m  (write-object segs object)
    (give [[200 ~[['etag' (etag:pl data.object)] cors]] ~])
  ::  +copy-object: CopyObject, within the one bucket
  ::
  ++  copy-object
    |=  [=who:pl key=@t segs=(list @t) dir=? src=@t]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?:  dir  (give (s3-error 400 'InvalidRequest' 'Nothing can be copied onto a directory.'))
    ?.  (may who & key)  (give denied)
    =/  raw=@t  (url-decode:pl (head (split-on:pl src '?')))
    =?  raw  (starts:pl raw '/')  (rsh [3 1] raw)
    ?.  (starts:pl raw 'pail/')
      (give (s3-error 400 'InvalidArgument' 'Objects copy only within the pail bucket.'))
    =/  from-key=@t  (rsh [3 5] raw)
    =/  from=(unit [segs=(list @t) dir=?])  (split-key:pl from-key)
    ?~  from  (give (no-such-key from-key))
    ;<  got=(unit [obj=object:pl when=@da])  bind:m  (read-object segs.u.from)
    ?~  got  (give (no-such-key from-key))
    ?.  |(open.obj.u.got (may who | from-key))  (give denied)
    ;<  clash=?  bind:m  (clashes (key-names:pl segs) 1 |)
    ?:  clash  (give clashed)
    ;<  old=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ;<  open=?  bind:m  (choose-open segs ?~(old ~ `open.obj.u.old))
    =/  =object:pl
      ?.  =(`'REPLACE' (get-header:pl 'x-amz-metadata-directive' heads))
        obj.u.got(open open)
      :^    data.obj.u.got
          (fall (get-header:pl 'content-type' heads) type.obj.u.got)
        request-meta
      open
    ;<  ~  bind:m  (write-object segs object)
    %+  give-xml  200
    %-  xml:pl
    %+  root:pl  'CopyObjectResult'
    :~  (tx:pl 'LastModified' (iso-date:pl now))
        (tx:pl 'ETag' (etag:pl data.object))
    ==
  ::  +put-acl: PutObjectAcl, private and public-read only
  ::
  ++  put-acl
    |=  [=who:pl key=@t segs=(list @t)]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?.  (may who & key)  (give denied)
    ;<  got=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ?~  got  (give (no-such-key key))
    =/  acl=(unit @t)  (get-header:pl 'x-amz-acl' heads)
    =/  open=?
      ?^  acl  ?=(?(%'public-read' %'public-read-write') u.acl)
      ?=(^ (find "http://acs.amazonaws.com/groups/global/AllUsers" (trip q:sent)))
    ;<  ~  bind:m  (write-object segs obj.u.got(open open))
    (give [[200 ~[cors]] ~])
  ::  +get-acl: GetObjectAcl: the owner, and everyone when it is open
  ::
  ++  get-acl
    |=  [=who:pl key=@t segs=(list @t)]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?.  (may who | key)  (give denied)
    ;<  got=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ?~  got  (give (no-such-key key))
    =/  owns=manx
      %+  el:pl  'Grant'
      ~[(el:pl 'Grantee' ~[(tx:pl 'ID' bucket:pl)]) (tx:pl 'Permission' 'FULL_CONTROL')]
    =/  all=manx
      %+  el:pl  'Grant'
      :~  (el:pl 'Grantee' ~[(tx:pl 'URI' 'http://acs.amazonaws.com/groups/global/AllUsers')])
          (tx:pl 'Permission' 'READ')
      ==
    %+  give-xml  200
    %-  xml:pl
    %+  root:pl  'AccessControlPolicy'
    :~  (el:pl 'Owner' ~[(tx:pl 'ID' bucket:pl)])
        (el:pl 'AccessControlList' ?:(open.obj.u.got ~[owns all] ~[owns]))
    ==
  ::  +remove: delete one key, or say why not, as S3 does. deleting what
  ::  is not there succeeds. deleting dir/ takes away the folder's marker
  ::  and leaves its contents. a folder with neither marker nor contents
  ::  goes, as S3 forgets a prefix with no keys under it.
  ::
  ++  remove
    |=  [=who:pl key=@t segs=(list @t) dir=?]
    =/  m  (fiber:fiber:nexus ,(unit simple-payload:http))
    ^-  form:m
    ?.  (may who & key)  (pure:m `denied)
    =/  names=path  (key-names:pl segs)
    ?:  dir
      =/  mark=road:tarball  (road [%& (weld /objects names) marker])
      ;<  there=?  bind:m  (peek-exists:io mark)
      ;<  ~  bind:m
        ?.  there  (pure:(fiber:fiber:nexus ,~) ~)
        (cull:io mark)
      ;<  ~  bind:m  (prune names)
      (pure:m ~)
    =/  file=road:tarball  (road [%& (object-rail names)])
    ;<  =view:nexus  bind:m  (peek:io file ~)
    ?.  ?=([%file *] view)  (pure:m ~)
    ;<  ~  bind:m  (cull:io file)
    ;<  ~  bind:m  (prune (snip names))
    (pure:m ~)
  ::  +prune: take away .dir, and each folder above it, while it is
  ::  empty and unmarked. the top of the store stays.
  ::
  ++  prune
    |=  dir=path
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?~  dir  (pure:m ~)
    =/  fold=road:tarball  (road [%| (weld /objects dir)])
    ;<  =view:nexus  bind:m  (peek-shallow:io fold ~)
    ?.  ?&  ?=([%ball *] view)
            =(~ dir.ball.view)
            =(0 (count-files:io view))
        ==
      (pure:m ~)
    ;<  ~  bind:m  (cull:io fold)
    (prune (snip `path`dir))
  ::  +read-object: the object stored at a key, and when it was written
  ::
  ++  read-object
    |=  segs=(list @t)
    =/  m  (fiber:fiber:nexus ,(unit [obj=object:pl when=@da]))
    ^-  form:m
    ;<  =view:nexus  bind:m  (peek:io (road [%& (object-rail (key-names:pl segs))]) ~)
    ?.  ?=([%file *] view)  (pure:m ~)
    ?.  =([/pail %object] p.sang.view)  (pure:m ~)
    =/  =reus:tarball  q.sang.view
    ?.  ?=([%& *] reus)  (pure:m ~)
    (pure:m `[!<(object:pl p.reus) da.cass.view])
  ::  +write-object: store an object, making the directories above it
  ::
  ++  write-object
    |=  [segs=(list @t) =object:pl]
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  names=path  (key-names:pl segs)
    ;<  ~  bind:m  (ensure-fold:io (road [%| /objects]) (layout (snip names)))
    (over:io (road [%& (object-rail names)]) [[/pail %object] object])
  ::  +marked: does the folder at this key have its marker, the object
  ::  S3 would hold at dir/?
  ::
  ++  marked
    |=  segs=(list @t)
    =/  m  (fiber:fiber:nexus ,?)
    ^-  form:m
    (peek-exists:io (road [%& (weld /objects (key-names:pl segs)) marker]))
  ::  +clashes: would storing at .names put a file where a directory is,
  ::  or the reverse? a name is one or the other, never both. .n counts
  ::  the names checked so far as ancestors.
  ::
  ++  clashes
    |=  [names=path n=@ud dir=?]
    =/  m  (fiber:fiber:nexus ,?)
    ^-  form:m
    ?:  (lth n (lent names))
      ;<  =view:nexus  bind:m  (peek:io (road [%& (object-rail (scag n names))]) ~)
      ?:  ?=([%file *] view)  (pure:m &)
      (clashes names +(n) dir)
    ?:  dir
      ;<  =view:nexus  bind:m  (peek:io (road [%& (object-rail names)]) ~)
      (pure:m ?=([%file *] view))
    ;<  =view:nexus  bind:m  (peek-shallow:io (road [%| (weld /objects names)]) ~)
    (pure:m ?=([%ball *] view))
  ::  +choose-open: whether a new write is open. the upload's x-amz-acl
  ::  decides; else an overwrite keeps what it had; else the collection's
  ::  setting.
  ::
  ++  choose-open
    |=  [segs=(list @t) old=(unit ?)]
    =/  m  (fiber:fiber:nexus ,?)
    ^-  form:m
    =/  acl=(unit @t)  (get-header:pl 'x-amz-acl' heads)
    ?^  acl  (pure:m ?=(?(%'public-read' %'public-read-write') u.acl))
    ?^  old  (pure:m u.old)
    ;<  conf=json  bind:m  read-config
    (pure:m (dir-open conf (snip (key-names:pl segs))))
  ::  +unchunk: the upload's bytes, its aws-chunked framing taken off
  ::
  ++  unchunk
    ^-  (unit octs)
    =/  sha=@t  (fall (get-header:pl 'x-amz-content-sha256' heads) '')
    =/  enc=@t  (fall (get-header:pl 'content-encoding' heads) '')
    ?.  |((starts:pl sha 'STREAMING-') ?=(^ (find "aws-chunked" (trip enc))))
      `sent
    (de-chunked:pl sent)
  ::  +request-meta: the request's x-amz-meta-* headers, names lowercased
  ::  and stripped
  ::
  ++  request-meta
    ^-  (map @t @t)
    %-  malt
    %+  murn  heads
    |=  [k=@t v=@t]
    ^-  (unit [@t @t])
    =/  low=@t  (crip (cass (trip k)))
    ?.  (starts:pl low 'x-amz-meta-')  ~
    `[(rsh [3 11] low) v]
  ::  +give-xml: answer with an xml body
  ::
  ++  give-xml
    |=  [code=@ud doc=octs]
    (give [[code ~[['content-type' 'application/xml'] cors]] `doc])
  ::
  ::  the web app
  ::
  ::  +app: a request to the web app. a guest may see the page of a public
  ::  collection, and is sent to log in for any other.
  ::
  ++  app
    |=  rest=(list @t)
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  method=@t  method.request.req
    =/  tidy=(list @t)
      ?~  rest  ~
      ?.  =('' (rear rest))  rest
      (snip `(list @t)`rest)
    ?.  owner
      ?.  =('GET' method)  (give (plain 403 'Forbidden'))
      ;<  conf=json  bind:m  read-config
      ?:  &(?=([%in ^] tidy) (dir-open conf (key-names:pl t.tidy)))
        (browse (key-names:pl t.tidy))
      =/  back=@t  (crip (en-urlt:html (trip url.request.req)))
      (give [[307 ['location' (cat 3 '/~/login?redirect=' back)]~] ~])
    ?:  =('GET' method)
      ?+  tidy  (give (plain 404 'Not found'))
        ~              (browse ~)
        [%in *]        (browse (key-names:pl t.tidy))
        [%item ^]      (item (key-names:pl t.tidy))
        [%settings ~]  settings
      ==
    ?.  =('POST' method)  (give (plain 405 'Method not allowed'))
    =/  form=(map @t @t)  (malt (parse-body:kv:html-utils body.request.req))
    ?+  tidy  (give (plain 404 'Not found'))
      [%delete ^]    (delete-dir (key-names:pl t.tidy))
      [%share ~]     (share form)
      [%key ~]       (key-action form)
      [%settings ~]  (save-settings form)
    ==
  ::  +browse: one collection's page. a guest's holds only what is public.
  ::
  ++  browse
    |=  dir=path
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  =view:nexus  bind:m  (peek:io (road [%| (weld /objects dir)]) ~)
    ?.  ?=([%ball *] view)  (give (plain 404 'No collection here'))
    ;<  conf=json  bind:m  read-config
    =/  =ball:tarball  ?:(owner ball.view (public ball.view dir conf))
    =/  subs=(list tile:ui)  (tiles ball wave.view dir conf)
    =/  own=(list item:ui)  (items ball wave.view dir)
    %-  give-page
    ?:  owner  (browse:ui dir subs own (dir-open conf dir))
    %^    guest:ui
        %+  skim  (turn (gulf 1 (lent dir)) |=(n=@ud `path`(scag n dir)))
        |=(at=path (dir-open conf at))
      subs
    own
  ::  +item: one item's page
  ::
  ++  item
    |=  names=path
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  segs=(list @t)  (turn names de-name:pl)
    =/  key=@t  (names-key:pl names)
    ;<  got=(unit [obj=object:pl when=@da])  bind:m  (read-object segs)
    ?~  got  (give (plain 404 'No such item'))
    =*  obj  obj.u.got
    ;<  conf=json  bind:m  read-config
    ;<  keys=(list access:pl)  bind:m  all-keys
    ;<  pages=eyre-pages:nexus  bind:m  ledger
    ;<  =view:nexus  bind:m  (peek:io (road [%| /objects]) ~)
    =/  =link:ui
      ?:  open.obj
        :+  %&  (cat 3 origin (key-path:pl key))
        (~(has by pages) (object-url:pl segs))
      :-  %|
      =/  acc=(unit access:pl)  (find-key keys key)
      ?~  acc  ~
      %+  turn  `(list [tape @ud])`~[["an hour" 3.600] ["a day" 86.400] ["a week" 604.800]]
      |=  [label=tape secs=@ud]
      [label (presign:pl u.acc (region conf) origin key now secs)]
    %-  give-page
    %^  detail:ui
      [names key type.obj p.data.obj when.u.got open.obj ~]
      link
    ?.  ?=([%ball *] view)  ~[~]
    [~ (sort (dirs-of ball.view ~) |=([a=path b=path] (aor (spud a) (spud b))))]
  ::  +settings: the settings page. the first visit makes an access key.
  ::
  ++  settings
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  keys=(list access:pl)  bind:m  all-keys
    ;<  keys=(list access:pl)  bind:m
      ?^  keys  (pure:(fiber:fiber:nexus ,(list access:pl)) keys)
      (fresh-key '' &)
    ;<  conf=json  bind:m  read-config
    (give-page (settings:ui origin (region conf) keys))
  ::  +share: set an item open or private, or a collection's default
  ::
  ++  share
    |=  form=(map @t @t)
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  open=?  =('1' (~(gut by form) 'open' '0'))
    =/  back=@t  (~(gut by form) 'back' '/grubbery/pail')
    =?  back  !(starts:pl back '/grubbery/pail')  '/grubbery/pail'
    ?:  (~(has by form) 'dir')
      ::  the top has no default: only an item or a collection is shared
      ?:  =('' (~(got by form) 'dir'))  (give (plain 400 'The top has no default'))
      ;<  conf=json  bind:m  read-config
      ;<  ~  bind:m  (write-config (set-dir-open conf (~(got by form) 'dir') open))
      (redirect back)
    =/  got=(unit [segs=(list @t) dir=?])  (split-key:pl (~(gut by form) 'key' ''))
    ?~  got  (give (plain 400 'Bad key'))
    ;<  obj=(unit [obj=object:pl when=@da])  bind:m  (read-object segs.u.got)
    ?~  obj  (give (plain 404 'No such item'))
    ;<  ~  bind:m  (write-object segs.u.got obj.u.obj(open open))
    (redirect back)
  ::  +delete-dir: delete a collection and everything in it, which S3 can
  ::  only do a key at a time. the cull clears its items' public pages. a
  ::  new collection of the same name starts private.
  ::
  ++  delete-dir
    |=  dir=path
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    =/  fold=road:tarball  (road [%| (weld /objects dir)])
    ;<  =view:nexus  bind:m  (peek-shallow:io fold ~)
    ?.  ?=([%ball *] view)  (give (plain 404 'No collection here'))
    ;<  ~  bind:m  (cull:io fold)
    ;<  ~  bind:m  (prune (snip dir))
    ;<  conf=json  bind:m  read-config
    ;<  ~  bind:m  (write-config (forget-dir conf (rap 3 (join '/' dir))))
    (give [[204 ~] ~])
  ::  +key-action: make an access key, or revoke one
  ::
  ++  key-action
    |=  form=(map @t @t)
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ?.  =('revoke' (~(gut by form) 'action' ''))
      ;<  *  bind:m  (fresh-key (~(gut by form) 'prefix' '') =('1' (~(gut by form) 'write' '0')))
      (redirect '/grubbery/pail/settings')
    =/  id=@t  (~(gut by form) 'id' '')
    ?.  ((sane %ta) id)  (give (plain 400 'Bad key id'))
    =/  file=road:tarball  (road [%& /keys (key-file id)])
    ;<  there=?  bind:m  (peek-exists:io file)
    ;<  ~  bind:m
      ?.  there  (pure:(fiber:fiber:nexus ,~) ~)
      (cull:io file)
    (redirect '/grubbery/pail/settings')
  ::  +save-settings: the region
  ::
  ++  save-settings
    |=  form=(map @t @t)
    =/  m  (fiber:fiber:nexus ,~)
    ^-  form:m
    ;<  conf=json  bind:m  read-config
    =/  region=@t  (~(gut by form) 'region' (region conf))
    ;<  ~  bind:m
      %-  write-config
      (pairs:enjs:format ~[['region' s+region] ['open' a+(turn (open-dirs conf) |=(d=@t s+d))]])
    (redirect '/grubbery/pail/settings')
  ::  +fresh-key: make an access key, from new entropy
  ::
  ++  fresh-key
    |=  [prefix=@t write=?]
    =/  m  (fiber:fiber:nexus ,(list access:pl))
    ^-  form:m
    ;<  eny=@uvJ  bind:m  get-entropy:io
    =/  =access:pl
      :^    (cat 3 'pail' (crip ((x-co:co 16) (end [3 8] eny))))
          (crip ((x-co:co 40) (end [3 20] (shax eny))))
        prefix
      write
    ;<  ~  bind:m
      (over:io (road [%& /keys (key-file id.access)]) [[/ %json] (access-to-json access)])
    (pure:m ~[access])
  ::  +all-keys: every access key
  ::
  ++  all-keys
    =/  m  (fiber:fiber:nexus ,(list access:pl))
    ^-  form:m
    ;<  =view:nexus  bind:m  (peek:io (road [%| /keys]) ~)
    %-  pure:m
    %+  murn  (file-entries:io view)
    |=  [name=@ta =sang:tarball]
    ^-  (unit access:pl)
    ?.  =([/ %json] p.sang)  ~
    ?.  ?=([%& *] q.sang)  ~
    `(access-from-json (head (split-on:pl name '.')) !<(json p.q.sang))
  ::  +read-config: config.json, or the default before it exists
  ::
  ++  read-config
    =/  m  (fiber:fiber:nexus ,json)
    ^-  form:m
    ;<  got=(unit json)  bind:m  (peek-as:io (road [%& / %'config.json']) ,json)
    (pure:m (fall got default-config:pl))
  ::  +write-config: replace config.json
  ::
  ++  write-config
    |=  conf=json
    (over:io (road [%& / %'config.json']) [[/ %json] conf])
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
  ::  +origin: the scheme and host this request reached the ship at
  ::
  ++  origin
    ^-  @t
    =/  host=@t  (fall (get-header:pl 'host' heads) 'localhost')
    =/  proto=@t
      %+  fall  (get-header:pl 'x-forwarded-proto' heads)
      ?:(secure.req 'https' 'http')
    (rap 3 ~[proto '://' host])
  ::  +give-page: answer with an html page
  ::
  ++  give-page
    |=  doc=@t
    (give [[200 ['content-type' 'text/html; charset=utf-8']~] `(as-octs:mimes:html doc)])
  ::  +redirect: send the browser on with a 303, so a reload does not post
  ::  again
  ::
  ++  redirect
    |=  to=@t
    (give [[303 ['location' to]~] ~])
  --
::
::  answers
::
::  +cors: lets a page on another origin read an answer
::
++  cors  `[@t @t]`['access-control-allow-origin' '*']
::  +preflight: the answer to a CORS preflight
::
++  preflight
  ^-  simple-payload:http
  :_  ~
  :-  200
  :~  cors
      ['access-control-allow-methods' 'GET, HEAD, PUT, POST, DELETE']
      ['access-control-allow-headers' '*']
      ['access-control-expose-headers' 'etag']
      ['access-control-max-age' '3000']
  ==
::  +s3-error: an S3 error, as xml
::
++  s3-error
  |=  [code=@ud err=@t msg=@t]
  ^-  simple-payload:http
  [[code ~[['content-type' 'application/xml'] cors]] `(error-xml:pl err msg)]
::
++  denied  (s3-error 403 'AccessDenied' 'Access Denied')
++  not-done  (s3-error 501 'NotImplemented' 'Pail does not do this yet.')
++  clashed  (s3-error 409 'OperationAborted' 'A name holds a file or a directory, never both.')
::  +no-such-key: the 404 for a key
::
++  no-such-key
  |=  key=@t
  ^-  simple-payload:http
  (s3-error 404 'NoSuchKey' (cat 3 'The specified key does not exist: ' key))
::  +plain: a short plain-text answer
::
++  plain
  |=  [code=@ud msg=@t]
  ^-  simple-payload:http
  [[code ['content-type' 'text/plain; charset=utf-8']~] `(as-octs:mimes:html msg)]
::
::  the store
::
::  +may: may .who read, or write, at .key?
::
++  may
  |=  [=who:pl write=? key=@t]
  ^-  ?
  ?-  -.who
    %owner  &
    %anon   |
    %key    &((starts:pl key prefix.access.who) |(!write write.access.who))
  ==
::  +marker: the grub that says a folder was made as dir/, so it stays
::  when empty. a key segment never encodes to this name: +en-name puts
::  two hex digits after every ~.
::
++  marker  %'~dir'
::  +marked-dir: an empty folder with its marker
::
++  marked-dir
  ^-  bole:tarball
  [`[~ ~ | (malt ~[[marker [[[/ %sig] ~] |]]])] ~]
::  +object-rail: where the object with these names lives, from the root
::
++  object-rail
  |=  names=path
  ^-  rail:tarball
  [(weld /objects (snip names)) (rear names)]
::  +layout: the bole of empty directories down to .dir, for +ensure-fold
::
++  layout
  |=  dir=path
  ^-  bole:tarball
  ?~  dir  empty-dir:loader
  (dir:loader [i.dir $(dir t.dir)]~)
::  +entries: every key in a ball of /objects. a folder with a marker
::  lists as a key ending in /, as S3 lists the object at dir/.
::
++  entries
  |=  [=ball:tarball =wave:nexus at=path]
  ^-  (list entry:pl)
  =/  dates=(map @ta cass:clay)  ?~(fil.wave ~ file.u.fil.wave)
  =/  files=(list entry:pl)
    ?~  fil.ball  ~
    %+  murn  ~(tap by contents.u.fil.ball)
    |=  [name=@ta =sang:tarball gain=? bang=(unit tang)]
    ^-  (unit entry:pl)
    =/  obj=(unit object:pl)  (as-object sang)
    ?~  obj  ~
    =/  when=@da  da:(~(gut by dates) name *cass:clay)
    `[(names-key:pl (snoc at name)) p.data.u.obj (etag:pl data.u.obj) when]
  =/  kids=(list [@ta ball:tarball])  ~(tap by dir.ball)
  |-  ^-  (list entry:pl)
  ?~  kids  files
  =/  name=@ta  -.i.kids
  =/  kid-wave=wave:nexus  (~(gut by dir.wave) name *wave:nexus)
  =/  when=@da  ?~(fil.kid-wave *@da da.fold.u.fil.kid-wave)
  =/  down=(list entry:pl)  (entries +.i.kids kid-wave (snoc at name))
  =/  rest=(list entry:pl)  (weld down $(kids t.kids))
  ?.  ?&(?=(^ fil.+.i.kids) (~(has by contents.u.fil.+.i.kids) marker))
    rest
  [[(cat 3 (names-key:pl (snoc at name)) '/') 0 empty-etag:pl when] rest]
::  +items: the objects directly in a ball, newest first, then by name
::
++  items
  |=  [=ball:tarball =wave:nexus at=path]
  ^-  (list item:ui)
  =/  dates=(map @ta cass:clay)  ?~(fil.wave ~ file.u.fil.wave)
  =-  %+  sort  -
      |=  [a=item:ui b=item:ui]
      ?:(=(when.a when.b) (aor key.a key.b) (gth when.a when.b))
  ?~  fil.ball  ~
  %+  murn  ~(tap by contents.u.fil.ball)
  |=  [name=@ta =sang:tarball gain=? bang=(unit tang)]
  ^-  (unit item:ui)
  =/  obj=(unit object:pl)  (as-object sang)
  ?~  obj  ~
  =/  names=path  (snoc at name)
  :-  ~
  :*  names
      (names-key:pl names)
      type.u.obj
      p.data.u.obj
      da:(~(gut by dates) name *cass:clay)
      open.u.obj
      ?.(?=(%other (kind:pl type.u.obj)) ~ (text-top:pl data.u.obj))
  ==
::  +folds: the collections directly in a ball, alphabetically, whatever
::  their case. the grub name settles a tie.
::
++  folds
  |=  =ball:tarball
  ^-  (list [name=@ta kid=ball:tarball])
  %+  sort  ~(tap by dir.ball)
  |=  [a=[name=@ta *] b=[name=@ta *]]
  (aor (alpha name.a) (alpha name.b))
::  +alpha: what a collection's name sorts by
::
++  alpha
  |=  name=@ta
  ^-  [@t @ta]
  [(crip (cass (trip (de-name:pl name)))) name]
::  +under: every item in a ball at any depth: its own newest first, then
::  those of each collection in turn
::
++  under
  |=  [=ball:tarball =wave:nexus at=path]
  ^-  (list item:ui)
  =/  down=(list (list item:ui))
    %+  turn  (folds ball)
    |=  [name=@ta kid=ball:tarball]
    (under kid (~(gut by dir.wave) name *wave:nexus) (snoc at name))
  (zing [(items ball wave at) down])
::  +tiled: what a square shows of a list: the first four as a grid, or
::  the first alone when there are fewer, so no cell is ever blank
::
++  tiled
  |*  all=(list)
  (scag ?:((lth (lent all) 4) 1 4) all)
::  +shots: a collection's picture, tiled from what its page lists, in
::  that order: its collections by name, then its items newest first. a
::  collection's own cell is tiled from the items under it; one with no
::  items gets no cell.
::
++  shots
  |=  [=ball:tarball =wave:nexus at=path]
  ^-  (list shot:ui)
  =/  subs=(list shot:ui)
    %+  murn  (folds ball)
    |=  [name=@ta kid=ball:tarball]
    ^-  (unit shot:ui)
    =/  inside=(list item:ui)
      (under kid (~(gut by dir.wave) name *wave:nexus) (snoc at name))
    =/  few=(list item:ui)  (tiled inside)
    ?~  few  ~
    ?~(t.few `[%& i.few] `[%| few])
  =/  own=(list shot:ui)
    (turn (items ball wave at) |=(=item:ui `shot:ui`[%& item]))
  =/  all=(list shot:ui)  (tiled `(list shot:ui)`(weld subs own))
  ::  a collection alone in the square fills it with its own four cells
  ?.  ?=([[%| *] ~] all)  all
  (turn p.i.all |=(=item:ui `shot:ui`[%& item]))
::  +tiles: the collections directly in a ball, by name
::
++  tiles
  |=  [=ball:tarball =wave:nexus at=path conf=json]
  ^-  (list tile:ui)
  %+  turn  (folds ball)
  |=  [name=@ta kid=ball:tarball]
  ^-  tile:ui
  =/  names=path  (snoc at name)
  =/  kid-wave=wave:nexus  (~(gut by dir.wave) name *wave:nexus)
  :^    names
      (add (lent (items kid kid-wave names)) ~(wyt by dir.kid))
    (shots kid kid-wave names)
  (dir-open conf names)
::  +public: a ball of /objects with only its open items and its public
::  collections, at every depth. a public collection inside a private one
::  goes with it.
::
++  public
  |=  [=ball:tarball at=path conf=json]
  ^-  ball:tarball
  %=    ball
      fil
    ?~  fil.ball  ~
    %=    fil.ball
        contents.u
      %-  malt
      %+  skim  ~(tap by contents.u.fil.ball)
      |=  [name=@ta =sang:tarball gain=? bang=(unit tang)]
      =/  obj=(unit object:pl)  (as-object sang)
      ?~(obj | open.u.obj)
    ==
  ::
      dir
    %-  malt
    %+  murn  ~(tap by dir.ball)
    |=  [name=@ta kid=ball:tarball]
    ^-  (unit [@ta ball:tarball])
    =/  names=path  (snoc at name)
    ?.  (dir-open conf names)  ~
    `[name (public kid names conf)]
  ==
::  +dirs-of: every directory in a ball, as names
::
++  dirs-of
  |=  [=ball:tarball at=path]
  ^-  (list path)
  %-  zing
  %+  turn  `(list [@ta ball:tarball])`~(tap by dir.ball)
  |=  [name=@ta kid=ball:tarball]
  ^-  (list path)
  [(snoc at name) (dirs-of kid (snoc at name))]
::  +as-object: a grub's content, if it is a good object
::
++  as-object
  |=  =sang:tarball
  ^-  (unit object:pl)
  ?.  =([/pail %object] p.sang)  ~
  ?.  ?=([%& *] q.sang)  ~
  `!<(object:pl p.q.sang)
::
::  keys and config
::
::  +key-file: the grub name of an access key
::
++  key-file
  |=  id=@t
  ^-  @ta
  ^-(@ta ^-(@ (cat 3 id '.json')))
::  +find-key: the first access key that may read .key
::
++  find-key
  |=  [keys=(list access:pl) key=@t]
  ^-  (unit access:pl)
  ?~  keys  ~
  ?:  (starts:pl key prefix.i.keys)  `i.keys
  $(keys t.keys)
::  +access-from-json: an access key as stored
::
++  access-from-json
  |=  [id=@t jon=json]
  ^-  access:pl
  :^    id
      (~(dug jo:json-utils jon) /secret so:dejs:format '')
    (~(dug jo:json-utils jon) /prefix so:dejs:format '')
  (~(dug jo:json-utils jon) /write bo:dejs:format |)
::  +access-to-json: an access key, to store. the id is the grub's name.
::
++  access-to-json
  |=  =access:pl
  ^-  json
  %-  pairs:enjs:format
  :~  ['secret' s+secret.access]
      ['prefix' s+prefix.access]
      ['write' b+write.access]
  ==
::  +region: the configured region
::
++  region
  |=  conf=json
  ^-  @t
  (~(dug jo:json-utils conf) /region so:dejs:format 'us-east-1')
::  +open-dirs: the collections whose new items start public, as names
::  joined with /
::
++  open-dirs
  |=  conf=json
  ^-  (list @t)
  (~(dug jo:json-utils conf) /open (ar:dejs:format so:dejs:format) ~)
::  +dir-open: do new items in this collection start public? never at
::  the top, even if an older config says so.
::
++  dir-open
  |=  [conf=json dir=path]
  ^-  ?
  ?~  dir  |
  =/  want=@t  (rap 3 (join '/' dir))
  (lien (open-dirs conf) |=(d=@t =(d want)))
::  +set-dir-open: config with a collection's default set
::
++  set-dir-open
  |=  [conf=json dir=@t open=?]
  ^-  json
  =/  dirs=(list @t)  (skip (open-dirs conf) |=(d=@t =(d dir)))
  =?  dirs  open  [dir dirs]
  (put-open-dirs conf dirs)
::  +forget-dir: config without the defaults of a collection and of those
::  inside it
::
++  forget-dir
  |=  [conf=json dir=@t]
  ^-  json
  %+  put-open-dirs  conf
  %+  skip  (open-dirs conf)
  |=(d=@t |(=(d dir) (starts:pl d (cat 3 dir '/'))))
::  +put-open-dirs: config with this list of collections that start public
::
++  put-open-dirs
  |=  [conf=json dirs=(list @t)]
  ^-  json
  %-  pairs:enjs:format
  :~  ['region' s+(region conf)]
      ['open' a+(turn dirs |=(d=@t s+d))]
  ==
--
