::  tests/markdown/integration/test-list-compliance: urbit-markdown's own tests at 75f6922,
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
  ++  test-ordered-list-interruption  |.
    ;:  weld
      %+  expect-eq
        !>  ^-  markdown:m
          :~  [%leaf %paragraph ~[[%text 'paragraph'] [%soft-line-break ~] [%text '2. item']]]
          ==
        !>((scan "paragraph\0a2. item\0a" markdown:de:md))
      %+  expect-eq
        !>  ^-  markdown:m
          :~  [%leaf %paragraph ~[[%text 'paragraph']]]
              :-  %container
              :*  %ol  0  '.'  1  ~[~[[%leaf %paragraph ~[[%text 'item']]]]]
              ==
          ==
        !>((scan "paragraph\0a1. item\0a" markdown:de:md))
    ==
  ::
  ++  test-list-rendering  |.
    ;:  weld
      %+  expect-eq
        !>("<div><ul><li>first continued</li><li>last</li></ul></div>")
        !>  %-  en-xml:html  %-  sail-en:md
          %-  scan  :-  "- first\0acontinued\0a- last\0a"
          markdown:de:md
      %+  expect-eq
        !>("<div><ul><li></li><li>last</li></ul></div>")
        !>  %-  en-xml:html  %-  sail-en:md
          %-  scan  :-  "-\0a- last\0a"
          markdown:de:md
      %+  expect-eq
        !>("<div><ul><li><p>first</p> <p>second paragraph</p></li><li><p>last</p></li></ul></div>")
        !>  %-  en-xml:html  %-  sail-en:md
          %-  scan  :-  "- first\0a\0a  second paragraph\0a- last\0a"
          markdown:de:md
      %+  expect-eq
        !>("<div><ul class=\"task-list\"><li>ordinary</li><li class=\"task-list-item\"><input type=\"checkbox\" checked=\"true\" disabled=\"disabled\" />done</li><li class=\"task-list-item\"><input type=\"checkbox\" disabled=\"disabled\" />open</li></ul></div>")
        !>  %-  en-xml:html  %-  sail-en:md
          %-  scan  :-  "- ordinary\0a- [X] done\0a- [ ] open\0a"
          markdown:de:md
      %+  expect-eq
        !>("<div><ul><li>parent<ul><li>child continued</li></ul></li></ul></div>")
        !>  %-  en-xml:html  %-  sail-en:md
          %-  scan  :-  "- parent\0a  - child\0a    continued\0a"
          markdown:de:md
    ==
--
