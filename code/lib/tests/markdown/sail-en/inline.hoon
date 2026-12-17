::  tests/markdown/sail-en/inline: urbit-markdown's own tests at 75f6922,
::  with each arm made a trap for this suite's runner
::
/<  m     /lib/sur/markdown.hoon
/<  test  /lib/test.hoon
/<  md    /lib/markdown.hoon
=,  test
%-  run-tests
!>
::
|%
  ::
  ::  Inline elements
  ::  ---------------
  ::
  ++  test-inline-escape  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ "*"] ~] ~]
        !>((escape:inline:sail-en:md [%escape '*']))
    ==
  ::
  ++  test-inline-text  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ "A quick brown fox"] ~] ~]
        !>((text:inline:sail-en:md [%text 'A quick brown fox']))
    ==
  ++  test-inline-entity  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ `tape`['&DifferentialD;' ~]] ~] ~]
        !>((entity:inline:sail-en:md [%entity 'DifferentialD']))
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ `tape`['&#17;' ~]] ~] ~]
        !>((entity:inline:sail-en:md [%entity '#17']))
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ `tape`['&#x2603;' ~]] ~] ~]
        !>((entity:inline:sail-en:md [%entity '#x2603']))
    ==
  ++  test-inline-link  |.
    =/  ref-links=(map @t urlt:ln:m)  %-  molt  :~
      ['asdf' `urlt:ln:m`[['https://ref.link' |] ~]]
      ['jkl' `urlt:ln:m`[['https://another.link' |] `'Sample']]
    ==
    ;:  weld
      :: Direct links
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://github.github.com/gfm"): the Github spec
        !>((link:inline:sail-en:md [%link ~[[%text 'the Github spec']] [%direct [['https://github.github.com/gfm' |] ~]]]))
      %+  expect-eq
        !>  ^-  manx  ;a(href "jkl", title "Some stuff"): asdf
        !>((link:inline:sail-en:md [%link ~[[%text 'asdf']] [%direct [['jkl' &] `'Some stuff']]]))
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://example.com/a%5Cb"): escaped
        !>((link:inline:sail-en:md [%link ~[[%text 'escaped']] [%direct [['https://example.com/a\\b' |] ~]]]))
      ::
      :: Reference link (full)
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://another.link", title "Sample"): asdf
        !>((link:~(inline sail-en:md ref-links) [%link ~[[%text 'asdf']] [%ref %full 'jkl']]))
      :: Reference link (collapsed)
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://ref.link"): asdf
        !>((link:~(inline sail-en:md ref-links) [%link ~[[%text 'asdf']] [%ref %collapsed 'asdf']]))
      :: Reference link (shortcut)
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://ref.link"): asdf
        !>((link:~(inline sail-en:md ref-links) [%link ~[[%text 'asdf']] [%ref %shortcut 'asdf']]))
    ==
  ::
  ++  test-inline-image  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  ;img(src "url", alt "Alt Text");
        !>((image:inline:sail-en:md [%image ~[[%text 'Alt Text']] [%direct [['url' |] ~]]]))
      %+  expect-eq
        !>  ^-  manx  ;img(src "url", alt "Alt] ] Text");
        !>((image:inline:sail-en:md [%image ~[[%text 'Alt] ] Text']] [%direct [['url' |] ~]]]))
      %+  expect-eq
        !>  ^-  manx  ;img(src "url", alt "Alt Text", title "Image title");
        !>((image:inline:sail-en:md [%image ~[[%text 'Alt Text']] [%direct [['url' |] `'Image title']]]))
      %+  expect-eq
        !>  ^-  manx  ;img(src "https://example.com/a%5Cb", alt "escaped");
        !>((image:inline:sail-en:md [%image ~[[%text 'escaped']] [%direct [['https://example.com/a\\b' |] ~]]]))
      %+  expect-eq
        !>  ^-  manx  ;img(src "img", alt "foo bar baz code", title "title");
        !>  %-  image:inline:sail-en:md
          :+  %image
            :~  [%text 'foo ']
                [%emphasis '*' ~[[%text 'bar']]]
                [%text ' ']
                [%link ~[[%text 'baz']] [%direct [['url' |] ~]]]
                [%text ' ']
                [%code-span 1 'code']
            ==
          [%direct [['img' |] `'title']]
    ==
  ::
  ++  test-inline-autolink  |.
    =/  escaped-link-text  "http://example.com/\\[\\"
    =/  escaped-email-text  "smoke\\@example.com"
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  ;a(href "https://example.com"): https://example.com
        !>((autolink:inline:sail-en:md [%autolink %uri 'https://example.com']))
      %+  expect-eq
        !>  ^-  manx  ;a(href "http://example.com/%5C%5B%5C"): {escaped-link-text}
        !>((autolink:inline:sail-en:md [%autolink %uri 'http://example.com/\\[\\']))
      %+  expect-eq
        !>  ^-  manx  ;a(href "mailto:smoke@example.com"): smoke@example.com
        !>((autolink:inline:sail-en:md [%autolink %email 'smoke@example.com']))
      %+  expect-eq
        !>  ^-  manx  ;a(href "mailto:smoke%5C@example.com"): {escaped-email-text}
        !>((autolink:inline:sail-en:md [%autolink %email 'smoke\\@example.com']))
    ==
  ::
  ++  test-inline-emphasis  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  ;em: the Github spec
        !>((emphasis:inline:sail-en:md [%emphasis '*' ~[[%text 'the Github spec']]]))
    ==
  ::
  ++  test-inline-strong  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  manx  ;strong: the Github spec
        !>((strong:inline:sail-en:md [%strong '*' ~[[%text 'the Github spec']]]))
    ==
  ::
  ++  test-inline-strikethru  |.
    %+  expect-eq
      !>  ^-  manx  ;del: oops
      !>((strikethru:inline:sail-en:md [%strikethru 1 ~[[%text 'oops']]]))
  ::
  ++  test-inline-code-block  |.
    ;:  weld
      %+  expect-eq
        !>  ;code: {"Some stuff `` with `tics` in it"}
        !>((code:inline:sail-en:md [%code-span 3 'Some stuff `` with `tics` in it']))
    ==
  ::
  ++  test-html  |.
    ;:  weld
      :: Complete XML nodes still render as markup.
      %+  expect-eq
        !>  ^-  manx  ;strong: ok
        !>((html:inline:sail-en:md [%html '<strong>ok</strong>']))
      :: Standalone tags cannot form a manx and safely render as text.
      %+  expect-eq
        !>  ^-  manx  [[%$ [%$ "<x-widget>"] ~] ~]
        !>((html:inline:sail-en:md [%html '<x-widget>']))
      %+  expect-eq
        !>("&lt;x-widget&gt;")
        !>((en-xml:html (html:inline:sail-en:md [%html '<x-widget>'])))
    ==
  ::
  ::  Whole paragraphs
  ::  ----------------
  ::
  ++  test-paragraphs  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  marl  :~  [[%$ [%$ "The most "] ~] ~]
                          ;strike: complete and
                          [[%$ [%$ " widely adopted specification is "] ~] ~]
                          ;a(href "https://github.github.com/gfm"): the Github spec
                          [[%$ [%$ ", which includes several non-standard extensions of the Markdown format"] ~] ~]
                      ==
        !>  %-  contents:inline:sail-en:md
            :~  [%text 'The most ']
                [%html '<strike>complete and</strike>']
                [%text ' widely adopted specification is ']
                [%link ~[[%text 'the Github spec']] [%direct [['https://github.github.com/gfm' |] ~]]]
                [%text ', which includes several non-standard extensions of the Markdown format']
            ==
    ==
--
