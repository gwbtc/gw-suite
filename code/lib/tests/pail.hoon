::  tests/pail: the pure half of the pail app, run without a ship
::
/<  test  /lib/test.hoon
/<  pl    /lib/pail.hoon
%-  run-tests:test
!>
|%
::  names: a key segment survives the trip through a grub name
::
++  test-names
  |.  ;:  weld
    (expect-eq:test !>(~.report.pdf) !>((en-name:pl 'report.pdf')))
    (expect-eq:test !>(~.~49~4d~47~200412.~4a~50~47) !>((en-name:pl 'IMG 0412.JPG')))
    (expect-eq:test !>('IMG 0412.JPG') !>((de-name:pl (en-name:pl 'IMG 0412.JPG'))))
    (expect-eq:test !>('a~b') !>((de-name:pl (en-name:pl 'a~b'))))
    (expect-eq:test !>(~.~2e~2e) !>((en-name:pl '..')))
    (expect-eq:test !>('..') !>((de-name:pl (en-name:pl '..'))))
  ==
::
++  test-split-key
  |.  ;:  weld
    (expect-eq:test !>(`(unit [(list @t) ?])`[~ ~['photos' 'cat.jpg'] |]) !>((split-key:pl 'photos/cat.jpg')))
    (expect-eq:test !>(`(unit [(list @t) ?])`[~ ~['photos'] &]) !>((split-key:pl 'photos/')))
    (expect-eq:test !>(`(unit [(list @t) ?])`~) !>((split-key:pl 'a//b')))
    (expect-eq:test !>(`(unit [(list @t) ?])`~) !>((split-key:pl '')))
  ==
::
++  test-object-url
  |.  ;:  weld
    (expect:test !>((cacheable:pl ~['Photos' 'My Cat.jpg'])))
    (expect:test !>(!(cacheable:pl ~['photos' '..'])))
    (expect-eq:test !>('/pail/photos/cat.jpg') !>((object-url:pl ~['photos' 'cat.jpg'])))
    (expect-eq:test !>('/pail/Photos/My%20Cat%20%281%29.jpg') !>((object-url:pl ~['Photos' 'My Cat (1).jpg'])))
    (expect-eq:test !>('/pail/a%20b/C.txt') !>((key-path:pl 'a b/C.txt')))
  ==
::
++  test-url-decode
  |.  ;:  weld
    (expect-eq:test !>('Café 日本') !>((url-decode:pl 'Caf%C3%A9%20%E6%97%a5%E6%9C%AC')))
    (expect-eq:test !>('a\0ab') !>((url-decode:pl 'a%0Ab')))
    (expect-eq:test !>('100% ~41') !>((url-decode:pl '100%25%20~41')))
    (expect-eq:test !>('50%') !>((url-decode:pl '50%')))
    (expect-eq:test !>('/pail/Caf%C3%A9') !>((key-path:pl (url-decode:pl 'Caf%C3%A9'))))
  ==
::  only an exact pdf type goes without the sandbox
::
++  test-kind
  |.  ;:  weld
    (expect-eq:test !>(%pdf) !>(`@tas`(kind:pl 'application/pdf')))
    (expect-eq:test !>(%other) !>(`@tas`(kind:pl 'application/pdf;,text/html')))
    (expect-eq:test !>(%image) !>(`@tas`(kind:pl 'image/PNG')))
  ==
::
++  test-text-top
  |.  ;:  weld
    (expect-eq:test !>(`(unit @t)`[~ 'a\0ab']) !>((text-top:pl (as-octs:mimes:html 'a\0ab'))))
    (expect-eq:test !>(`(unit @t)`~) !>((text-top:pl [0 0])))
    (expect-eq:test !>(`(unit @t)`~) !>((text-top:pl [4 'PK\03'])))
    ::  trailing zero bytes count
    (expect-eq:test !>(`(unit @t)`~) !>((text-top:pl [4 'ab'])))
  ==
::  the AWS documentation's GET Object example, signed with a header
::
++  test-sigv4-header
  |.  %+  expect-eq:test
    !>('f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41')
  !>  %:  signature:pl
        'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY'
        '20130524'  'us-east-1'  '20130524T000000Z'
        :*  'GET'  '/test.txt'  ~
            :~  ['host' 'examplebucket.s3.amazonaws.com']
                ['range' 'bytes=0-9']
                ['x-amz-content-sha256' 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855']
                ['x-amz-date' '20130524T000000Z']
            ==
            'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'
        ==
      ==
::  the AWS documentation's presigned url example
::
++  test-sigv4-presigned
  |.  %+  expect-eq:test
    !>('aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404')
  !>  %:  signature:pl
        'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY'
        '20130524'  'us-east-1'  '20130524T000000Z'
        :*  'GET'  '/test.txt'
            :~  ['X-Amz-Algorithm' 'AWS4-HMAC-SHA256']
                ['X-Amz-Credential' 'AKIAIOSFODNN7EXAMPLE/20130524/us-east-1/s3/aws4_request']
                ['X-Amz-Date' '20130524T000000Z']
                ['X-Amz-Expires' '86400']
                ['X-Amz-SignedHeaders' 'host']
            ==
            ~[['host' 'examplebucket.s3.amazonaws.com']]
            'UNSIGNED-PAYLOAD'
        ==
      ==
::
++  test-parse-auth
  |.  %+  expect-eq:test
    !>  `(unit sig:pl)`[~ 'AKID' '20130524' 'us-east-1' ~['host' 'x-amz-date'] 'abc' '' ~]
  !>  %-  parse-auth:pl
      'AWS4-HMAC-SHA256 Credential=AKID/20130524/us-east-1/s3/aws4_request, SignedHeaders=host;x-amz-date, Signature=abc'
::
++  test-dates
  |.  ;:  weld
    (expect-eq:test !>(`(unit @da)`[~ ~2013.5.24..01.02.03]) !>((de-amz-date:pl '20130524T010203Z')))
    (expect-eq:test !>('20130524T010203Z') !>((en-amz-date:pl ~2013.5.24..01.02.03)))
    (expect-eq:test !>('Fri, 24 May 2013 01:02:03 GMT') !>((http-date:pl ~2013.5.24..01.02.03)))
    (expect-eq:test !>('2013-05-24T01:02:03.000Z') !>((iso-date:pl ~2013.5.24..01.02.03)))
  ==
::
++  test-list-keys
  =/  all=(list entry:pl)
    %+  turn  `(list @t)`~['a.txt' 'photos/' 'photos/1.jpg' 'photos/2.jpg' 'videos/']
    |=(k=@t [k 0 '' *@da])
  |.  ;:  weld
    %+  expect-eq:test  !>(~['a.txt'])
    !>((turn contents:(list-keys:pl all '' '/' '' 1.000) head))
    %+  expect-eq:test  !>(~['photos/' 'videos/'])
    !>(prefixes:(list-keys:pl all '' '/' '' 1.000))
    %+  expect-eq:test  !>(~['photos/' 'photos/1.jpg' 'photos/2.jpg'])
    !>((turn contents:(list-keys:pl all 'photos/' '/' '' 1.000) head))
    ::  a page of two, then the rest after the token
    =/  one  (list-keys:pl all '' '/' '' 2)
    ;:  weld
      (expect:test !>(truncated.one))
      (expect-eq:test !>(`(unit @t)`[~ 'photos/']) !>(next.one))
      (expect-eq:test !>(~['videos/']) !>(prefixes:(list-keys:pl all '' '/' 'photos/' 2)))
    ==
  ==
::
++  test-chunked
  |.  %+  expect-eq:test
    !>(`(unit octs)`[~ 11 'hello world'])
  !>  %-  de-chunked:pl
      (as-octs:mimes:html 'b;chunk-signature=x\0d\0ahello world\0d\0a0;chunk-signature=y\0d\0a\0d\0a')
::
++  test-delete-keys
  |.  %+  expect-eq:test
    !>(`(unit [? (list @t)])`[~ & ~['a' 'b/c']])
  !>  %-  delete-keys:pl
      '<?xml version="1.0"?><Delete><Object><Key>a</Key></Object><Object><Key>b/c</Key></Object><Quiet>true</Quiet></Delete>'
--
