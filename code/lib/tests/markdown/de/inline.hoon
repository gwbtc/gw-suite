::  tests/markdown/de/inline: urbit-markdown's own tests at 75f6922,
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
      %+  expect-eq  !>(`escape:inline:m`[%escape '*'])  !>((scan "\\*" escape:inline:de:md))
      %+  expect-eq  !>(`escape:inline:m`[%escape '`'])  !>((scan "\\`" escape:inline:de:md))
      %+  expect-eq  !>(`escape:inline:m`[%escape '<'])  !>((scan "\\<" escape:inline:de:md))
      %+  expect-eq  !>(`escape:inline:m`[%escape '>'])  !>((scan "\\>" escape:inline:de:md))
    ==
  ::
  ++  test-inline-text  |.
    ;:  weld
      %+  expect-eq  !>(`text:inline:m`[%text 'A quick brown fox'])  !>((scan "A quick brown fox" text:inline:de:md))
    ==
  ++  test-entity  |.
    ;:  weld
      %+  expect-eq  !>(`entity:inline:m`[%entity 'DifferentialD'])  !>((scan "&DifferentialD;" entity:inline:de:md))
      %+  expect-eq  !>(`entity:inline:m`[%entity 'frac12'])  !>((scan "&frac12;" entity:inline:de:md))
      %+  expect-eq  !>(`entity:inline:m`[%entity '#17'])  !>((scan "&#17;" entity:inline:de:md))
      %+  expect-eq  !>(`entity:inline:m`[%entity '#x2603'])  !>((scan "&#x2603;" entity:inline:de:md))
      %+  expect-eq  !>(`entity:inline:m`[%entity '#XCAFE'])  !>((scan "&#XCAFE;" entity:inline:de:md))
    ==
  ::
  ++  test-inline-link  |.
    ;:  weld
      :: Backfill helper function
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%ref %collapsed 'asdf']])
        !>((backfill-ref-link:md [%link ~[[%text 'asdf']] [%ref %collapsed '']]))
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%ref %shortcut 'asdf']])
        !>((backfill-ref-link:md [%link ~[[%text 'asdf']] [%ref %shortcut '']]))
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'foo '] [%emphasis '*' ~[[%text 'bar']]]] [%ref %collapsed 'foo *bar*']])
        !>((scan "[foo *bar*][]" link:inline:de:md))
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%strong '*' ~[[%text 'foo']]] [%text ' bar']] [%ref %shortcut '**foo** bar']])
        !>((scan "[**foo** bar]" link:inline:de:md))
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%image ~[[%text 'alt']] [%direct [['img' |] ~]]]] [%ref %collapsed '![alt](img)']])
        !>((scan "[![alt](img)][]" link:inline:de:md))
      ::
      :: Direct links
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'the Github spec']] [%direct [['https://github.github.com/gfm' |] ~]]])
        !>((scan "[the Github spec](https://github.github.com/gfm)" link:inline:de:md))
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%direct [['jkl' &] `'Some stuff']]])
        !>((scan "[asdf](<jkl> 'Some stuff')" link:inline:de:md))
      ::
      :: Reference link (full)
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%ref %full 'jkl']])
        !>((scan "[asdf][jkl]" link:inline:de:md))
      :: Reference link (collapsed)
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%ref %collapsed 'asdf']])
        !>((scan "[asdf][]" link:inline:de:md))
      :: Reference link (shortcut)
      %+  expect-eq
        !>(`link:inline:m`[%link ~[[%text 'asdf']] [%ref %shortcut 'asdf']])
        !>((scan "[asdf]" link:inline:de:md))
    ==
  ::
  ++  test-inline-image  |.
    ;:  weld
      %+  expect-eq
        !>(`image:inline:m`[%image ~[[%text 'Alt Text']] [%direct [['url' |] ~]]])
        !>((scan "![Alt Text](url)" image:inline:de:md))
      %+  expect-eq
        !>(`image:inline:m`[%image ~[[%text 'Alt'] [%escape ']'] [%text ' '] [%escape ']'] [%text ' Text']] [%direct [['url' |] ~]]])
        !>((scan "![Alt\\] \\] Text](url)" image:inline:de:md))
      %+  expect-eq
        !>  ^-  image:inline:m
          :+  %image
            :~  [%text 'foo ']
                [%emphasis '*' ~[[%text 'bar']]]
                [%text ' ']
                [%link ~[[%text 'baz']] [%direct [['url' |] ~]]]
                [%text ' ']
                [%code-span 1 'code']
            ==
          [%direct [['img' |] `'title']]
        !>((scan "![foo *bar* [baz](url) `code`](img \"title\")" image:inline:de:md))
      %+  expect-eq
        !>(`image:inline:m`[%image ~[[%text 'Alt Text']] [%ref %collapsed 'Alt Text']])
        !>((scan "![Alt Text][]" image:inline:de:md))
      %+  expect-eq
        !>(`image:inline:m`[%image ~[[%text 'Alt Text']] [%ref %shortcut 'Alt Text']])
        !>((scan "![Alt Text]" image:inline:de:md))
    ==
  ::
  ++  test-inline-autolink  |.
    ;:  weld
      %+  expect-eq
        !>(`autolink:inline:m`[%autolink %uri 'https://example.com/a?b=c'])
        !>((scan "<https://example.com/a?b=c>" autolink:inline:de:md))
      %+  expect-eq
        !>(`autolink:inline:m`[%autolink %email 'smoke@example.com'])
        !>((scan "<smoke@example.com>" autolink:inline:de:md))
      %+  expect-eq
        !>(`autolink:inline:m`[%autolink %uri 'foo+bar.baz-qux:thing'])
        !>((scan "<foo+bar.baz-qux:thing>" autolink:inline:de:md))
      %+  expect-eq
        !>(`autolink:inline:m`[%autolink %uri 'http://example.com/\\[\\'])
        !>((scan "<http://example.com/\\[\\>" autolink:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%html '<asdf>']])
        !>((scan "<asdf>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '<x:thing>']])
        !>((scan "<x:thing>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%html '<br>']])
        !>((scan "<br>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%html '</i>']])
        !>((scan "</i>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '<smoke@-example.com>']])
        !>((scan "<smoke@-example.com>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '<smoke@example-.com>']])
        !>((scan "<smoke@example-.com>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '<https://example.com bad>']])
        !>((scan "<https://example.com bad>" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '<smoke@example.com!>']])
        !>((scan "<smoke@example.com!>" contents:inline:de:md))
    ==
  ::
  ++  test-inline-emphasis  |.
    ;:  weld
      :: With '*'
      %+  expect-eq
        !>(`contents:inline:m`~[[%emphasis '*' ~[[%text 'the Github spec']]]])
        !>((scan "*the Github spec*" contents:inline:de:md))
      :: With '_'
      %+  expect-eq
        !>(`contents:inline:m`~[[%emphasis '_' ~[[%text 'the Github spec']]]])
        !>((scan "_the Github spec_" contents:inline:de:md))
    ==
  ::
  ++  test-inline-strong  |.
    ;:  weld
      :: With '*'
      %+  expect-eq
        !>(`contents:inline:m`~[[%strong '*' ~[[%text 'the Github spec']]]])
        !>((scan "**the Github spec**" contents:inline:de:md))
      :: With '_'
      %+  expect-eq
        !>(`contents:inline:m`~[[%strong '_' ~[[%text 'the Github spec']]]])
        !>((scan "__the Github spec__" contents:inline:de:md))
      :: With nested inlines
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  :+  %strong
                '*'
              :~  [%text 'the ']
                  [%emphasis '*' ~[[%text 'Github']]]
                  [%text ' ']
                  [%strikethru 1 ~[[%text 'spec']]]
              ==
          ==
        !>((scan "**the *Github* ~spec~**" contents:inline:de:md))
    ==
  ::
  ++  test-inline-strikethru  |.
    ;:  weld
      :: One '~'
      %+  expect-eq
        !>(`contents:inline:m`~[[%strikethru 1 ~[[%text 'oops']]]])
        !>((scan "~oops~" contents:inline:de:md))
      :: Two '~'
      %+  expect-eq
        !>(`contents:inline:m`~[[%strikethru 2 ~[[%text 'oops']]]])
        !>((scan "~~oops~~" contents:inline:de:md))
      :: Two '~' with a single '~' in the body
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  [%strikethru 2 ~[[%text 'oops~ hehe']]]
          ==
        !>((scan "~~oops~ hehe~~" contents:inline:de:md))
      :: Three or more '~' characters are literal, per GFM example 493
      %+  expect-eq
        !>(`contents:inline:m`~[[%text 'This will ~~~not~~~ strike.']])
        !>((scan "This will ~~~not~~~ strike." contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '~~~~not~~~~']])
        !>((scan "~~~~not~~~~" contents:inline:de:md))
    ==
  ::
  ++  test-inline-code-block  |.
    ;:  weld
      %+  expect-eq
        !>(`code:inline:m`[%code-span 3 'Some stuff `` with `tics` in it'])
        !>((scan "```Some stuff `` with `tics` in it```" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 1 'Some stuff `` with ```tics``` in it'])
        !>((scan "`Some stuff `` with ```tics``` in it`" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 2 'foo ` bar'])
        !>((scan "`` foo ` bar ``" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 1 ' `` '])
        !>((scan "`  ``  `" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 1 '  '])
        !>((scan "`  `" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 2 'foo bar   baz'])
        !>((scan "``\0afoo\0abar  \0abaz\0a``" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 1 'foo `` bar'])
        !>((scan "` foo `` bar `" code:inline:de:md))
      %+  expect-eq
        !>(`code:inline:m`[%code-span 1 'foo bar baz'])
        !>((scan "`foo\0d\0abar\0dbaz`" code:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text '```foo``']])
        !>((scan "```foo``" contents:inline:de:md))
    ==
  ::
  ++  test-html  |.
    ;:  weld
      %+  expect-eq
        !>(`html:inline:m`[%html '<a href="asdf"><strike>Some text</strike></a>'])
        !>((scan "<a href=\"asdf\"><strike>Some text</strike></a>" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<x-widget data-id=1>'])
        !>((scan "<x-widget data-id=1>" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<x-widget\0a data-id="1">'])
        !>((scan "<x-widget\0a data-id=\"1\">" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '</x-widget>'])
        !>((scan "</x-widget>" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<!-- comment -->'])
        !>((scan "<!-- comment -->" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<?target value?>'])
        !>((scan "<?target value?>" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<!custom declaration>'])
        !>((scan "<!custom declaration>" html:inline:de:md))
      %+  expect-eq
        !>(`html:inline:m`[%html '<![CDATA[<not-markup>]]>'])
        !>((scan "<![CDATA[<not-markup>]]>" html:inline:de:md))
    ==
  ::
  ::  Whole paragraphs
  ::  ----------------
  ::
  ++  test-paragraphs  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  contents:inline:m
            :~  [%text 'The most ']
                [%html '<strike>complete and</strike>']
                [%text ' widely adopted specification is ']
                [%link ~[[%text 'the Github spec']] [%direct [['https://github.github.com/gfm' |] ~]]]
                [%text ', which includes several non-standard extensions of the ']
                [%entity 'middot']
                [%text ' Markdown format']
            ==
        !>((scan "The most <strike>complete and</strike> widely adopted specification is [the Github spec](https://github.github.com/gfm), which includes several non-standard extensions of the &middot; Markdown format" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m
            :~  [%escape '&']
                [%text 'middot;']
            ==
        !>((scan "\\&middot;" contents:inline:de:md))
    ==
  ::
  ++  test-emphasis-and-strong-interactions  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  contents:inline:m  :~
              [%emphasis '_' ~[[%strong '*' ~[[%text 'You can']]] [%text ' combine them']]]
            ==
        !>((scan "_**You can** combine them_" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m  :~
              [%strong '_' ~[[%text 'Or the '] [%emphasis '*' ~[[%text 'other way']]] [%text ' around']]]
            ==
        !>((scan "__Or the *other way* around__" contents:inline:de:md))
    ==
  ::
  ++  test-commonmark-delimiter-runs  |.
    ;:  weld
      %+  expect-eq
        !>(`contents:inline:m`~[[%text 'a * foo bar*']])
        !>((scan "a * foo bar*" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text 'a*"foo"*']])
        !>((scan "a*\"foo\"*" contents:inline:de:md))
      %+  expect-eq
        !>(`contents:inline:m`~[[%text 'foo_bar_baz']])
        !>((scan "foo_bar_baz" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  [%emphasis '*' ~[[%strong '*' ~[[%text 'foo']]]]]
          ==
        !>((scan "***foo***" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  [%emphasis '*' ~[[%text 'foo '] [%emphasis '*' ~[[%text 'bar']]] [%text ' baz']]]
          ==
        !>((scan "*foo *bar* baz*" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  [%strong '*' ~[[%text 'foo '] [%strong '*' ~[[%text 'bar']]] [%text ' baz']]]
          ==
        !>((scan "**foo **bar** baz**" contents:inline:de:md))
      %+  expect-eq
        !>  ^-  contents:inline:m
          :~  [%text 'foo']
              [%emphasis '*' ~[[%strong '*' ~[[%text 'bar']]]]]
              [%text 'baz']
          ==
        !>((scan "foo***bar***baz" contents:inline:de:md))
    ==
  ::
  ++  test-link-with-image-in-it  |.
    %+  expect-eq
      !>  ^-  contents:inline:m  :~
            [%link ~[[%image ~[[%text 'GitHub license']] [%direct ['https://img.shields.io/badge/license-MIT-blue.svg' |] ~]]] [%direct ['https://github.com/facebook/react/blob/main/LICENSE' |] ~]]
          ==
      !>((scan "[![GitHub license](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/facebook/react/blob/main/LICENSE)" contents:inline:de:md))
--
