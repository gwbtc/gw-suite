::  /lib/pail: what a stored file is, how an S3 key becomes a grub, and
::  the S3 wire format: signatures, listings and xml
::
::    every arm here is a pure function, so the tests run without a ship.
::    the nexus that serves the store is /nex/pail/app.hoon.
::
|%
::  $object: one stored file
::
+$  object
  $:  data=octs                 ::  the bytes
      type=@t                   ::  content-type as uploaded
      meta=(map @t @t)          ::  x-amz-meta-* headers, names lowercased
      open=?                    ::  anyone may GET it
  ==
::  $entry: one key as a listing shows it. a directory lists as its key
::  with a trailing /, and no bytes.
::
+$  entry  [key=@t size=@ud etag=@t when=@da]
::  $access: one access key, as stored in /keys/<id>.json
::
+$  access  [id=@t secret=@t prefix=@t write=?]
::  $who: who a request is from, once its credentials check out
::
+$  who
  $%  [%anon ~]
      [%owner ~]
      [%key =access]
  ==
::  $sig: a SigV4 signature's parts, from a header or a presigned query
::
+$  sig
  $:  id=@t                     ::  access key id
      day=@t                    ::  the scope's date, YYYYMMDD
      region=@t
      signed=(list @t)          ::  signed header names, lowercased
      signature=@t
      when=@t                   ::  x-amz-date, YYYYMMDDTHHMMSSZ
      expires=(unit @ud)        ::  seconds, for a presigned url only
  ==
::  $listing: one page of a ListObjects answer
::
+$  listing
  $:  contents=(list entry)
      prefixes=(list @t)
      truncated=?
      next=(unit @t)            ::  the last key or prefix given
  ==
::  +bucket: the one bucket. its name is the url prefix the store answers on.
::
++  bucket  'pail'
::  +max-body: the largest single upload, the aws cli's multipart threshold
::
++  max-body  8.388.608
::  +empty-etag: the etag of no bytes, which a directory lists with
::
++  empty-etag  (etag [0 0])
::  +default-config: config.json at install
::
++  default-config
  ^-  json
  %-  pairs:enjs:format
  :~  ['region' s+'us-east-1']
      ['open' a+~]
  ==
::
::  names
::
::  +plain-char: a byte a grub name may hold as itself
::
++  plain-char
  |=  c=@
  ^-  ?
  ?|  &((gte c 'a') (lte c 'z'))
      &((gte c '0') (lte c '9'))
      =('.' c)
      =('-' c)
      =('_' c)
  ==
::  +en-name: one key segment as a grub name. a-z, 0-9, ., - and _ pass
::  through; any other byte is ~ and two hex digits. a segment of dots
::  alone is encoded whole, so it cannot read as . or ..
::
++  en-name
  |=  seg=@t
  ^-  @ta
  =/  cs=(list @)  (rip 3 seg)
  =/  dots=?  (levy cs |=(c=@ =('.' c)))
  =/  out=tape
    %-  zing
    %+  turn  cs
    |=  c=@
    ^-  tape
    ?:  &(!dots (plain-char c))  [c ~]
    ['~' ((x-co:co 2) c)]
  ^-(@ta ^-(@ (crip out)))
::  +de-name: a grub name as the key segment it encodes
::
++  de-name
  |=  nam=@ta
  ^-  @t
  (unescape nam '~')
::  +unescape: a cord with each .esc and two hex digits turned back into
::  the byte they spell. an .esc without its digits stands for itself.
::
++  unescape
  |=  [txt=@t esc=@]
  ^-  @t
  =/  cs=(list @)  (rip 3 txt)
  =|  out=(list @)
  |-  ^-  @t
  ?~  cs  (rep 3 (flop out))
  ?.  ?&  =(esc i.cs)
          ?=([@ @ *] t.cs)
          ?=(^ (hex-val i.t.cs))
          ?=(^ (hex-val i.t.t.cs))
      ==
    $(cs t.cs, out [i.cs out])
  =/  hi=@  (need (hex-val i.t.cs))
  =/  lo=@  (need (hex-val i.t.t.cs))
  $(cs t.t.t.cs, out [(add (mul 16 hi) lo) out])
::  +hex-val: one hex digit's value
::
++  hex-val
  |=  c=@
  ^-  (unit @)
  ?:  &((gte c '0') (lte c '9'))  `(sub c '0')
  ?:  &((gte c 'a') (lte c 'f'))  `(sub c 87)
  ?:  &((gte c 'A') (lte c 'F'))  `(sub c 55)
  ~
::  +split-key: an S3 key as its segments, and whether it ends in /,
::  which names a directory. ~ for a key with an empty segment.
::
++  split-key
  |=  key=@t
  ^-  (unit [segs=(list @t) dir=?])
  =/  raw=(list @t)  (split-on key '/')
  =/  dir=?  ?~(raw | =('' (rear raw)))
  =/  parts=(list @t)  ?.(dir raw (snip raw))
  ?:  |(=(~ parts) (lien parts |=(s=@t =('' s))))  ~
  `[parts dir]
::  +key-names: a key's segments as grub names under /objects
::
++  key-names
  |=  segs=(list @t)
  ^-  path
  (turn segs en-name)
::  +names-key: grub names under /objects as the key they store
::
++  names-key
  |=  names=path
  ^-  @t
  (rap 3 (join '/' (turn names de-name)))
::  +cacheable: may the key's url go in eyre's cache? any key may but
::  one with a . or .. segment, which the kernel refuses.
::
++  cacheable
  |=  segs=(list @t)
  ^-  ?
  (levy segs |=(s=@t ?!(?=(?(%'.' %'..') s))))
::  +object-url: where a key is served, and cached when open: its
::  segments percent-encoded as AWS encodes them, which is how browsers
::  and SDKs send them
::
++  object-url
  |=  segs=(list @t)
  ^-  @t
  (key-path (rap 3 (join '/' segs)))
::  +key-path: the url path of any key, each segment percent-encoded
::
++  key-path
  |=  key=@t
  ^-  @t
  (rap 3 (turn [bucket (split-on key '/')] |=(s=@t (cat 3 '/' (aws-encode s)))))
::
::  objects as http
::
::  +etag: the quoted hex sha-256 of the bytes
::
++  etag
  |=  data=octs
  ^-  @t
  (rap 3 ~['"' (sha-hex data) '"'])
::  +sha-hex: the lowercase hex sha-256 of some bytes
::
++  sha-hex
  |=  data=octs
  ^-  @t
  (crip ((x-co:co 64) (rev 3 32 (shay p.data q.data))))
::  +object-headers: what every answer carrying an object says. sandbox
::  keeps an uploaded html or svg file from running script on the ship's
::  own origin, with the owner's session. a pdf goes without it, as chrome
::  will not show a sandboxed pdf, and its script never sees the page.
::
++  object-headers
  |=  =object
  ^-  header-list:http
  %+  weld
    ^-  header-list:http
    :*  ['content-type' type.object]
        ['etag' (etag data.object)]
        ['x-content-type-options' 'nosniff']
        ['access-control-allow-origin' '*']
        ?:  ?=(%pdf (kind type.object))  ~
        ['content-security-policy' 'sandbox']~
    ==
  %+  turn  ~(tap by meta.object)
  |=([k=@t v=@t] [(cat 3 'x-amz-meta-' k) v])
::  +object-page: the page eyre caches for an open object
::
++  object-page
  |=  =object
  ^-  simple-payload:http
  [[200 (object-headers object)] `data.object]
::  +type-mite: a content-type as a mime path, its parameters dropped
::
++  type-mite
  |=  type=@t
  ^-  mite
  =/  bare=@t  (trim (head (split-on type ';')))
  %+  turn  (split-on (crip (cass (trip bare))) '/')
  |=(s=@t ^-(@ta ^-(@ s)))
::  +kind: what a content-type previews as. a pdf is matched whole: a
::  browser reads 'application/pdf;,text/html' as html, and +object-headers
::  must not serve that without its sandbox.
::
++  kind
  |=  type=@t
  ^-  ?(%image %video %audio %pdf %other)
  =/  low=@t  (crip (cass (trip type)))
  ?:  =('application/pdf' low)  %pdf
  ?+  (head (split-on low '/'))  %other
    %image  %image
    %video  %video
    %audio  %audio
  ==
::  +text-top: the first 2 KB of a file that reads as text, for its
::  thumbnail. the bytes decide, since many text files arrive as
::  octet-stream: a control byte other than tab, newline, form feed or
::  return in the first 512 means binary.
::
++  text-top
  |=  data=octs
  ^-  (unit @t)
  ?:  =(0 p.data)  ~
  ::  a cord drops trailing zero bytes, so ask for each byte by place
  ?.  %+  levy  (gulf 0 (dec (min 512 p.data)))
      |=  i=@ud
      =/  c=@  (cut 3 [i 1] q.data)
      |((gte c ' ') ?=(?(%9 %10 %12 %13) c))
    ~
  `(end [3 2.048] q.data)
::
::  text
::
::  +split-on: a cord split at every .sep byte
::
++  split-on
  |=  [txt=@t sep=@]
  ^-  (list @t)
  =/  cs=(list @)  (rip 3 txt)
  =|  cur=(list @)
  =|  out=(list @t)
  |-  ^-  (list @t)
  ?~  cs  (flop [(rep 3 (flop cur)) out])
  ?:  =(sep i.cs)  $(cs t.cs, cur ~, out [(rep 3 (flop cur)) out])
  $(cs t.cs, cur [i.cs cur])
::  +trim: a cord without spaces or tabs at either end
::
++  trim
  |=  txt=@t
  ^-  @t
  =/  cs=(list @)  (rip 3 txt)
  |-
  ?:  &(?=(^ cs) ?=(?(%' ' %'\09') i.cs))  $(cs t.cs)
  =.  cs  (flop cs)
  |-
  ?:  &(?=(^ cs) ?=(?(%' ' %'\09') i.cs))  $(cs t.cs)
  (rep 3 (flop cs))
::  +squeeze: a header value as SigV4 signs it: trimmed, inner runs of
::  spaces cut to one
::
++  squeeze
  |=  txt=@t
  ^-  @t
  =/  cs=(list @)  (rip 3 (trim txt))
  =|  out=(list @)
  |-  ^-  @t
  ?~  cs  (rep 3 (flop out))
  ?:  &(=(' ' i.cs) ?=([%' ' *] out))  $(cs t.cs)
  $(cs t.cs, out [i.cs out])
::  +starts: does .txt begin with .pre?
::
++  starts
  |=  [txt=@t pre=@t]
  ^-  ?
  =(pre (end [3 (met 3 pre)] txt))
::  +digits: a run of decimal digits as a number
::
++  digits
  |=  cs=(list @)
  ^-  (unit @ud)
  ?:  =(~ cs)  ~
  =|  n=@ud
  |-  ^-  (unit @ud)
  ?~  cs  `n
  ?.  &((gte i.cs '0') (lte i.cs '9'))  ~
  $(cs t.cs, n (add (mul 10 n) (sub i.cs '0')))
::  +aws-encode: percent-encode every byte but A-Z a-z 0-9 - . _ ~,
::  uppercase, as SigV4 wants
::
++  aws-encode
  |=  txt=@t
  ^-  @t
  (crip (en-urlt:html (trip txt)))
::  +url-decode: percent-decoded. +de-urlt:html refuses an escape whose
::  first digit is 0 or a capital, so any name outside ascii.
::
++  url-decode
  |=  txt=@t
  ^-  @t
  (unescape txt '%')
::
::  requests
::
::  +split-url: a request url as its raw path and raw query
::
++  split-url
  |=  url=@t
  ^-  [pax=@t query=@t]
  =/  cs=(list @)  (rip 3 url)
  =/  at=(unit @ud)  (find "?" cs)
  ?~  at  [url '']
  [(rep 3 (scag u.at cs)) (rep 3 (slag +(u.at) cs))]
::  +path-segs: a raw path as its decoded segments. a trailing / leaves
::  an empty last segment.
::
++  path-segs
  |=  pax=@t
  ^-  (list @t)
  =/  parts=(list @t)  (split-on pax '/')
  =?  parts  ?=([%$ *] parts)  t.parts
  (turn parts url-decode)
::  +parse-query: a raw query as its decoded pairs, in order
::
++  parse-query
  |=  query=@t
  ^-  (list [key=@t val=@t])
  %+  murn  (split-on query '&')
  |=  part=@t
  ^-  (unit [@t @t])
  ?:  =('' part)  ~
  =/  cs=(list @)  (rip 3 part)
  =/  at=(unit @ud)  (find "=" cs)
  ?~  at  `[(url-decode part) '']
  `[(url-decode (rep 3 (scag u.at cs))) (url-decode (rep 3 (slag +(u.at) cs)))]
::  +get-header: every value of a header, by case-blind name, joined
::  with commas as SigV4 joins them
::
++  get-header
  |=  [name=@t heads=header-list:http]
  ^-  (unit @t)
  =/  want=tape  (cass (trip name))
  =/  hits=(list @t)
    %+  murn  heads
    |=  [key=@t value=@t]
    ?.(=(want (cass (trip key))) ~ `value)
  ?~  hits  ~
  `(rap 3 (join ',' hits))
::  +de-chunked: an aws-chunked body as its bytes. chunk signatures and
::  trailers are dropped, not checked.
::
++  de-chunked
  |=  body=octs
  ^-  (unit octs)
  =|  at=@ud
  =|  parts=(list octs)
  |-  ^-  (unit octs)
  ?:  (gte at p.body)  ~
  =/  eol=(unit @ud)  (find-crlf body at)
  ?~  eol  ~
  =/  line=@t  (cut 3 [at (sub u.eol at)] q.body)
  =/  size=(unit @ud)  (hex-num (head (split-on line ';')))
  ?~  size  ~
  ?:  =(0 u.size)
    =/  all=(list octs)  (flop parts)
    `[(roll (turn all head) add) (can 3 all)]
  =/  from=@ud  (add u.eol 2)
  ?:  (gth (add from u.size) p.body)  ~
  %=  $
    at     (add from (add u.size 2))
    parts  [[u.size (cut 3 [from u.size] q.body)] parts]
  ==
::  +find-crlf: where the next \0d\0a starts, at or after .at
::
++  find-crlf
  |=  [body=octs at=@ud]
  ^-  (unit @ud)
  |-
  ?:  (gte +(at) p.body)  ~
  ?:  =(0xa0d (cut 3 [at 2] q.body))  `at
  $(at +(at))
::  +hex-num: hex digits as a number
::
++  hex-num
  |=  txt=@t
  ^-  (unit @ud)
  =/  cs=(list @)  (rip 3 (trim txt))
  ?:  =(~ cs)  ~
  =|  n=@ud
  |-  ^-  (unit @ud)
  ?~  cs  `n
  =/  v=(unit @)  (hex-val i.cs)
  ?~  v  ~
  $(cs t.cs, n (add (mul 16 n) u.v))
::
::  SigV4
::
::  +parse-auth: the parts of a SigV4 authorization header. .when is
::  left empty: it comes from the x-amz-date header.
::
++  parse-auth
  |=  auth=@t
  ^-  (unit sig)
  =/  pre=@t  'AWS4-HMAC-SHA256 '
  ?.  (starts auth pre)  ~
  =/  fields=(map @t @t)
    %-  malt
    %+  murn  (split-on (rsh [3 (met 3 pre)] auth) ',')
    |=  field=@t
    ^-  (unit [@t @t])
    =/  cs=(list @)  (rip 3 (trim field))
    =/  at=(unit @ud)  (find "=" cs)
    ?~  at  ~
    `[(rep 3 (scag u.at cs)) (rep 3 (slag +(u.at) cs))]
  =/  cred=(unit @t)  (~(get by fields) 'Credential')
  =/  heads=(unit @t)  (~(get by fields) 'SignedHeaders')
  =/  sign=(unit @t)  (~(get by fields) 'Signature')
  ?.  &(?=(^ cred) ?=(^ heads) ?=(^ sign))  ~
  =/  scope=(list @t)  (split-on u.cred '/')
  ?.  ?=([@ @ @ %s3 %'aws4_request' ~] scope)  ~
  `[i.scope i.t.scope i.t.t.scope (split-on u.heads ';') u.sign '' ~]
::  +parse-presigned: the parts of a presigned url's query, or ~ when it
::  is not one
::
++  parse-presigned
  |=  query=(list [key=@t val=@t])
  ^-  (unit sig)
  =/  q=(map @t @t)  (malt query)
  ?.  =(`'AWS4-HMAC-SHA256' (~(get by q) 'X-Amz-Algorithm'))  ~
  =/  cred=(unit @t)  (~(get by q) 'X-Amz-Credential')
  =/  date=(unit @t)  (~(get by q) 'X-Amz-Date')
  =/  exp=(unit @t)  (~(get by q) 'X-Amz-Expires')
  =/  heads=(unit @t)  (~(get by q) 'X-Amz-SignedHeaders')
  =/  sign=(unit @t)  (~(get by q) 'X-Amz-Signature')
  ?.  ?&(?=(^ cred) ?=(^ date) ?=(^ exp) ?=(^ heads) ?=(^ sign))  ~
  =/  scope=(list @t)  (split-on u.cred '/')
  ?.  ?=([@ @ @ %s3 %'aws4_request' ~] scope)  ~
  =/  secs=(unit @ud)  (digits (rip 3 u.exp))
  ?~  secs  ~
  :-  ~
  [i.scope i.t.scope i.t.t.scope (split-on u.heads ';') u.sign u.date secs]
::  +canonical-uri: a raw path, each segment decoded and encoded again
::
++  canonical-uri
  |=  pax=@t
  ^-  @t
  ?:  =('' pax)  '/'
  (rap 3 (join '/' (turn (split-on pax '/') |=(s=@t (aws-encode (url-decode s))))))
::  +canonical-query: decoded pairs encoded and sorted, as SigV4 signs them
::
++  canonical-query
  |=  query=(list [key=@t val=@t])
  ^-  @t
  =/  enc=(list [k=@t v=@t])
    (turn query |=([k=@t v=@t] [(aws-encode k) (aws-encode v)]))
  =/  sorted=(list [k=@t v=@t])
    %+  sort  enc
    |=  [a=[k=@t v=@t] b=[k=@t v=@t]]
    ?.  =(k.a k.b)  (aor k.a k.b)
    (aor v.a v.b)
  (rap 3 (join '&' (turn sorted |=([k=@t v=@t] (rap 3 ~[k '=' v])))))
::  +canonical: the canonical request. .heads are the signed headers,
::  in signed order, with their values.
::
+$  canonical
  $:  method=@t
      pax=@t
      query=(list [@t @t])
      heads=(list [@t @t])
      payload=@t
  ==
::  +scope: the credential scope of a day and region
::
++  scope
  |=  [day=@t region=@t]
  ^-  @t
  (rap 3 ~[day '/' region '/s3/aws4_request'])
::  +bytes: a cord as big-endian bytes, for the hash functions
::
++  bytes
  |=  txt=@t
  ^-  byts
  [(met 3 txt) (swp 3 txt)]
::  +mac: hmac-sha256 of a cord under a key
::
++  mac
  |=  [key=byts msg=@t]
  ^-  byts
  [32 (hmac-sha256l:hmac:crypto key (bytes msg))]
::  +signature: the SigV4 signature of a canonical request
::
++  signature
  |=  [secret=@t day=@t region=@t when=@t canon=canonical]
  ^-  @t
  =/  signed-names=(list @t)  (turn heads.canon head)
  =/  head-lines=(list @t)
    (turn heads.canon |=([k=@t v=@t] (rap 3 ~[k ':' (squeeze v) '\0a'])))
  =/  request=@t
    %+  rap  3
    :~  method.canon  '\0a'
        (canonical-uri pax.canon)  '\0a'
        (canonical-query query.canon)  '\0a'
        (rap 3 head-lines)  '\0a'
        (rap 3 (join ';' signed-names))  '\0a'
        payload.canon
    ==
  =/  text=@t
    %+  rap  3
    :~  'AWS4-HMAC-SHA256\0a'  when  '\0a'
        (scope day region)  '\0a'
        (sha-hex (as-octs:mimes:html request))
    ==
  =/  k=byts  (mac (bytes (cat 3 'AWS4' secret)) day)
  =.  k  (mac k region)
  =.  k  (mac k 's3')
  =.  k  (mac k 'aws4_request')
  (crip ((x-co:co 64) dat:(mac k text)))
::  +presign: a url that lets anyone GET .key until .secs from .now
::
++  presign
  |=  [=access region=@t origin=@t key=@t now=@da secs=@ud]
  ^-  @t
  =/  when=@t  (en-amz-date now)
  =/  day=@t  (end [3 8] when)
  =/  host=@t  (rear (split-on origin '/'))
  =/  pax=@t  (key-path key)
  =/  query=(list [@t @t])
    :~  ['X-Amz-Algorithm' 'AWS4-HMAC-SHA256']
        ['X-Amz-Credential' (rap 3 ~[id.access '/' (scope day region)])]
        ['X-Amz-Date' when]
        ['X-Amz-Expires' (crip (a-co:co secs))]
        ['X-Amz-SignedHeaders' 'host']
    ==
  =/  sign=@t
    %-  signature
    [secret.access day region when ['GET' pax query ~[['host' host]] 'UNSIGNED-PAYLOAD']]
  (rap 3 ~[origin pax '?' (canonical-query query) '&X-Amz-Signature=' sign])
::
::  dates
::
::  +de-amz-date: YYYYMMDDTHHMMSSZ as a date
::
++  de-amz-date
  |=  txt=@t
  ^-  (unit @da)
  =/  cs=(list @)  (rip 3 txt)
  ?.  ?&(=(16 (lent cs)) =('T' (snag 8 cs)) =('Z' (snag 15 cs)))  ~
  =/  y=(unit @ud)  (digits (scag 4 cs))
  =/  mo=(unit @ud)  (digits (swag [4 2] cs))
  =/  d=(unit @ud)  (digits (swag [6 2] cs))
  =/  h=(unit @ud)  (digits (swag [9 2] cs))
  =/  mi=(unit @ud)  (digits (swag [11 2] cs))
  =/  s=(unit @ud)  (digits (swag [13 2] cs))
  ?.  ?&(?=(^ y) ?=(^ mo) ?=(^ d) ?=(^ h) ?=(^ mi) ?=(^ s))  ~
  ?.  ?&((gte u.mo 1) (lte u.mo 12) (gte u.d 1) (lte u.d 31) (lth u.h 24) (lth u.mi 60) (lth u.s 61))
    ~
  `(year [& u.y] u.mo [u.d u.h u.mi u.s ~])
::  +en-amz-date: a date as YYYYMMDDTHHMMSSZ
::
++  en-amz-date
  |=  da=@da
  ^-  @t
  =/  d=date  (yore da)
  (crip "{(a-co:co y.d)}{(two m.d)}{(two d.t.d)}T{(two h.t.d)}{(two m.t.d)}{(two s.t.d)}Z")
::  +iso-date: a date as 2026-12-17T16:44:47.000Z, for listings
::
++  iso-date
  |=  da=@da
  ^-  @t
  =/  d=date  (yore da)
  (crip "{(a-co:co y.d)}-{(two m.d)}-{(two d.t.d)}T{(two h.t.d)}:{(two m.t.d)}:{(two s.t.d)}.000Z")
::  +http-date: a date as Thu, 17 Dec 2026 16:44:47 GMT, for headers.
::  1970-01-01 was a Thursday.
::
++  http-date
  |=  da=@da
  ^-  @t
  =/  d=date  (yore da)
  =/  day=@ud  (mod (add 4 (div (sub da ~1970.1.1) ~d1)) 7)
  =/  dn=tape  (snag day `(list tape)`~["Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat"])
  =/  mn=tape
    %+  snag  (dec m.d)
    `(list tape)`~["Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec"]
  (crip "{dn}, {(two d.t.d)} {mn} {(a-co:co y.d)} {(two h.t.d)}:{(two m.t.d)}:{(two s.t.d)} GMT")
::  +two: a number below 100 in two digits
::
++  two
  |=  n=@ud
  ^-  tape
  ?:  (lth n 10)  ['0' (a-co:co n)]
  (a-co:co n)
::
::  listings
::
::  +list-keys: one page of keys under .prefix, after .after, grouped at
::  .delim. .all is every key, sorted.
::
++  list-keys
  |=  [all=(list entry) prefix=@t delim=@t after=@t max=@ud]
  ^-  listing
  =/  plen=@ud  (met 3 prefix)
  ::  a token ending in the delimiter, longer than the prefix, was a
  ::  common prefix: every key under it was given with it
  =/  rolled=?
    ?&  !=('' delim)
        (gth (met 3 after) plen)
        (gte (met 3 after) (met 3 delim))
        (starts (rsh [3 (sub (met 3 after) (met 3 delim))] after) delim)
    ==
  =/  hits=(list entry)
    %+  skim  all
    |=  e=entry
    ?&  (starts key.e prefix)
        |(=('' after) &(!=(key.e after) (aor after key.e)))
        |(!rolled !(starts key.e after))
    ==
  =|  out=(list entry)
  =|  pre=(list @t)
  =|  seen=(set @t)
  =|  last=@t
  =|  n=@ud
  |-  ^-  listing
  ?~  hits  [(flop out) (flop pre) | ~]
  ?:  =(n max)  [(flop out) (flop pre) & `last]
  =/  rest=tape  (trip (rsh [3 plen] key.i.hits))
  =/  cut=(unit @ud)  ?:(=('' delim) ~ (find (trip delim) rest))
  ?~  cut
    $(hits t.hits, out [i.hits out], last key.i.hits, n +(n))
  =/  common=@t  (end [3 :(add plen u.cut (met 3 delim))] key.i.hits)
  ?:  (~(has in seen) common)  $(hits t.hits)
  %=  $
    hits  t.hits
    pre   [common pre]
    seen  (~(put in seen) common)
    last  common
    n     +(n)
  ==
::
::  xml
::
::  +xml: a document, with its declaration
::
++  xml
  |=  =manx
  ^-  octs
  =/  body=tape  (en-xml:html manx)
  (as-octs:mimes:html (crip (weld "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" body)))
::  +el: an element. S3's names are capitalised, so they are cords.
::
++  el
  |=  [tag=@ kids=marl]
  ^-  manx
  [[`@tas`tag ~] kids]
::  +root: the top element, in S3's namespace
::
++  root
  |=  [tag=@ kids=marl]
  ^-  manx
  [[`@tas`tag ~[[%xmlns "http://s3.amazonaws.com/doc/2006-03-01/"]]] kids]
::  +tx: an element holding text
::
++  tx
  |=  [tag=@ val=@t]
  ^-  manx
  =/  txt=manx  [[%$ [%$ (trip val)]~] ~]
  [[`@tas`tag ~] ~[txt]]
::  +error-xml: an S3 error
::
++  error-xml
  |=  [code=@t msg=@t]
  ^-  octs
  (xml (el 'Error' ~[(tx 'Code' code) (tx 'Message' msg)]))
::  +list-xml: a ListObjects answer, either version. keys are url-encoded
::  when the client asked for encoding-type=url.
::
++  list-xml
  |=  $:  v2=?
          prefix=@t
          delim=@t
          after=@t
          max=@ud
          url=?
          =listing
      ==
  ^-  octs
  =/  show=$-(@t @t)
    ?.  url  |=(k=@t k)
    |=(k=@t (rap 3 (join '/' (turn (split-on k '/') aws-encode))))
  =/  count=@ud  (add (lent contents.listing) (lent prefixes.listing))
  %-  xml
  %+  root  'ListBucketResult'
  ;:  weld
    :~  (tx 'Name' bucket)
        (tx 'Prefix' (show prefix))
        (tx 'MaxKeys' (crip (a-co:co max)))
        (tx 'IsTruncated' ?:(truncated.listing 'true' 'false'))
    ==
    ?:(=('' delim) ~ ~[(tx 'Delimiter' (show delim))])
    ?.(url ~ ~[(tx 'EncodingType' 'url')])
    ?.  v2
      :-  (tx 'Marker' after)
      ?~(next.listing ~ ~[(tx 'NextMarker' (show u.next.listing))])
    :-  (tx 'KeyCount' (crip (a-co:co count)))
    ;:  weld
      ?:(=('' after) ~ ~[(tx 'ContinuationToken' after)])
      ?~(next.listing ~ ~[(tx 'NextContinuationToken' u.next.listing)])
    ==
    %+  turn  contents.listing
    |=  e=entry
    %+  el  'Contents'
    :~  (tx 'Key' (show key.e))
        (tx 'LastModified' (iso-date when.e))
        (tx 'ETag' etag.e)
        (tx 'Size' (crip (a-co:co size.e)))
        (tx 'StorageClass' 'STANDARD')
    ==
    %+  turn  prefixes.listing
    |=(p=@t (el 'CommonPrefixes' ~[(tx 'Prefix' (show p))]))
  ==
::  +delete-keys: the keys a DeleteObjects body names, and whether it
::  asked for a quiet answer
::
++  delete-keys
  |=  body=@t
  ^-  (unit [quiet=? keys=(list @t)])
  =/  doc=(unit manx)  (de-xml:html body)
  ?~  doc  ~
  :-  ~
  :-  =('true' (child-text c.u.doc 'Quiet'))
  %+  murn  c.u.doc
  |=  m=manx
  ^-  (unit @t)
  ?.  =('Object' n.g.m)  ~
  =/  k=@t  (child-text c.m 'Key')
  ?:(=('' k) ~ `k)
::  +child-text: the text of the first child named .tag, or ''
::
++  child-text
  |=  [kids=marl tag=@]
  ^-  @t
  ?~  kids  ''
  ?.  =(tag n.g.i.kids)  $(kids t.kids)
  %-  crip
  %-  zing
  %+  turn  c.i.kids
  |=  m=manx
  ^-  tape
  ?.  =(%$ n.g.m)  ""
  ?~  a.g.m  ""
  v.i.a.g.m
--
