::  tests/markdown/integration/test-get-headers: urbit-markdown's own tests at 75f6922,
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
  ++  test-get-headers  |.
    ;:  weld
      %+  expect-eq
        !>(~[[1 "asdf jkl"] [2 "sdf2"] [4 "Heading 4"] [1 "Top heading"]])
        !>  %-  get-headers:md  %-  rash  :_  markdown:de:md
          '''
          # asdf *jkl*
          Some body text

          ## [sdf2](/some-link)
          > # jkl
          > Yeah
          > you know

          #### Heading 4
          - not much stuff
          - Yep

          # Top heading

          '''
    ==
  ++  test-image-description-in-header  |.
    %+  expect-eq
      !>(~[[1 "Before descriptive text after"]])
      !>  %-  get-headers:md  %-  rash  :_  markdown:de:md
        '''
        # Before ![*descriptive* [text](https://example.com)](image.png) after
        '''
--
