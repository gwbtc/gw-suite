::  tests/paste: the pure half of the paste app, run without a ship
::
/<  test  /lib/test.hoon
/<  pt    /lib/paste.hoon
%-  run-tests:test
!>
|%
++  test-make-tags
  |.  ;:  weld
    (expect-eq:test !>(`paste:pt`[%text 'hi']) !>((make:pt 'text' 'hi')))
    (expect-eq:test !>(`paste:pt`[%html '<p>']) !>((make:pt 'html' '<p>')))
    (expect-eq:test !>(`paste:pt`[%text 'hi']) !>((make:pt 'nonsense' 'hi')))
    (expect:test !>(=(%mark -:(make:pt 'mark' '# hi'))))
  ==
::  the source survives the parse byte for byte
::
++  test-mark-keeps-source
  |.  %+  expect-eq:test  !>('*a*  \0a\0a- b')
  !>((source:pt (make-mark:pt '*a*  \0a\0a- b')))
::
++  test-parse-path
  |.  ;:  weld
    (expect-eq:test !>(`(unit path)``/) !>((parse-path:pt '/')))
    (expect-eq:test !>(`(unit path)``/blog) !>((parse-path:pt '/blog')))
    (expect-eq:test !>(`(unit path)``/blog/hello-world) !>((parse-path:pt 'blog/hello-world')))
    (expect-eq:test !>(`(unit path)``(stab '/a/~b/c_d/9')) !>((parse-path:pt '/a/~b/c_d/9')))
    (expect-eq:test !>(`(unit path)`~) !>((parse-path:pt '/blog/')))
    (expect-eq:test !>(`(unit path)`~) !>((parse-path:pt '/blog//x')))
    (expect-eq:test !>(`(unit path)`~) !>((parse-path:pt '/Blog')))
    (expect-eq:test !>(`(unit path)`~) !>((parse-path:pt '/index.paste')))
    (expect-eq:test !>(`(unit path)`~) !>((parse-path:pt '/a b')))
  ==
::
++  test-url
  |.  ;:  weld
    (expect-eq:test !>('/') !>((url:pt /)))
    (expect-eq:test !>('/blog/hello') !>((url:pt /blog/hello)))
  ==
::  suggestions always pass the address rules
::
++  test-suggest
  |.  ;:  weld
    (expect:test !>(?=(^ (parse-path:pt (suggest:pt 0)))))
    (expect:test !>(?=(^ (parse-path:pt (suggest:pt 0v1a.b2c3d.4e5f6)))))
    (expect-eq:test !>(7) !>((met 3 (suggest:pt 0v1a.b2c3d))))
  ==
::
++  test-title
  |.  ;:  weld
    (expect-eq:test !>('/notes') !>((title:pt [%text '# not a title'] /notes)))
    (expect-eq:test !>('Hello *you*') !>((title:pt (make-mark:pt 'intro\0a\0a# Hello \\*you\\*\0a') /x)))
    (expect-eq:test !>('Hello you') !>((title:pt (make-mark:pt '# Hello **you**') /x)))
    (expect-eq:test !>('/x') !>((title:pt (make-mark:pt '## only h2') /x)))
    (expect-eq:test !>('Mine') !>((title:pt [%html '<HTML><Title lang=en>\0a Mine </TITLE>'] /x)))
    (expect-eq:test !>('/') !>((title:pt [%html '<p>no title</p>'] /)))
  ==
::
++  test-add-style
  =/  link=@t  '<link rel="stylesheet" href="/grubbery/paste/page.css">'
  |.  ;:  weld
    %+  expect-eq:test
      !>((rap 3 '<!doctype html><html><HEAD>' link '<title>t</title></head></html>' ~))
      !>((add-style:pt '<!doctype html><html><HEAD><title>t</title></head></html>'))
    %+  expect-eq:test
      !>((rap 3 '<html><head lang="en">' link '</head></html>' ~))
      !>((add-style:pt '<html><head lang="en"></head></html>'))
    %+  expect-eq:test
      !>((rap 3 '<html>' link '<header>x</header></html>' ~))
      !>((add-style:pt '<html><header>x</header></html>'))
    %+  expect-eq:test
      !>((rap 3 '<!DOCTYPE html>' link '<p>x</p>' ~))
      !>((add-style:pt '<!DOCTYPE html><p>x</p>'))
    %+  expect-eq:test
      !>((cat 3 link '<p>x</p>'))
      !>((add-style:pt '<p>x</p>'))
  ==
::  our pages carry a doctype, our style, and escape the user's text
::
++  test-page
  |.  ;:  weld
    %+  expect-eq:test
      !>  %-  crip
          ;:  weld
            "<!doctype html><html><head><meta charset=\"utf-8\" />"
            "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />"
            "<title>/t</title><link rel=\"stylesheet\" href=\"/grubbery/paste/page.css\" />"
            "</head><body class=\"text\"><pre>a &lt;b&gt; &amp; c\0a</pre></body></html>"
          ==
      !>((page:pt [%text 'a <b> & c\0a'] /t))
    %-  expect:test  !>
    =/  out=tape  (trip (page:pt (make-mark:pt '# Hi\0a\0atext') /t))
    ?&  ?=(^ (find "<title>Hi</title>" out))
        ?=(^ (find "<article><h1>Hi</h1>" out))
    ==
  ==
::
++  test-unix
  |.  (expect-eq:test !>('a\0ab\0a') !>((unix:pt 'a\0d\0ab\0d\0a')))
::  the mime type carries the tag, and the source round-trips
::
++  test-media
  |.  ;:  weld
    (expect-eq:test !>(/text/markdown) !>((media:pt %mark)))
    (expect-eq:test !>(/text/html) !>((media:pt %html)))
    (expect-eq:test !>(/text/plain) !>((media:pt %text)))
  ==
--
