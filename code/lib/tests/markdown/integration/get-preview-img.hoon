::  tests/markdown/integration/test-get-preview-img: urbit-markdown's own tests at 75f6922,
::  with each arm made a trap for this suite's runner
::
/<  m     /lib/sur/markdown.hoon
/<  test  /lib/test.hoon
/<  md    /lib/markdown.hoon
=,  test
%-  run-tests
!>
::
:: Fixtures
=/  urlt1=urlt:ln:m  [['/url' |] `'title']
=/  urlt2=urlt:ln:m  [['/jfwkel' |] ~]
::
|%
  ++  test-leaf-node  |.
    ;:  weld
      :: Test single image
      %+  expect-eq
        !>(`text:url:urlt1)
        !>((process-inline:get-preview-img:md [%image ~[[%text 'jkl']] [%direct urlt1]]))
      :: Test image with ref link
      %+  expect-eq
        !>(`text:url:urlt1)
        !>((~(process-inline get-preview-img:md (molt ~[['asdf' urlt1]])) [%image ~[[%text 'jkl']] [%ref %full 'asdf']]))
      :: Reference lookup is normalized and unresolved references are ignored
      %+  expect-eq
        !>(`text:url:urlt1)
        !>((~(process-inline get-preview-img:md (molt ~[['foo bar' urlt1]])) [%image ~[[%text 'jkl']] [%ref %full ' FOO\09 BAR ']]))
      %+  expect-eq
        !>(~)
        !>((~(process-inline get-preview-img:md *(map @t urlt:ln:m)) [%image ~[[%text 'jkl']] [%ref %full 'missing']]))
      :: Test node with no images
      %+  expect-eq
        !>(~)
        !>((process-node:get-preview-img:md [%leaf [%heading %atx 1 ~[[%text 'Asdf']]]]))
      :: Items with image should produce 1 item
      %+  expect-eq
        !>(`text:url:urlt2)
        !>((process-node:get-preview-img:md [%leaf [%paragraph ~[[%text 'text'] [%image ~[[%text 'jkl']] [%direct urlt2]]]]]))
      :: Items with 2 image should produce still only 1 item
      %+  expect-eq
        !>(`text:url:urlt1)
        !>  %-  process-node:get-preview-img:md
            :-  %container
            :-  %block-quote
            :~  [%leaf [%heading %atx 1 ~[[%text 'Asdf']]]]
                [%leaf [%paragraph ~[[%image ~[[%text 'url1']] [%direct urlt1]]]]]
                :-  %container
                :-  %block-quote
                :~  [%leaf [%heading %atx 1 ~[[%text 'Asdf'] [%image ~[[%text 'url2']] [%direct urlt2]]]]]
                    [%leaf [%link-ref-definition 'url2' urlt2]]
                ==
            ==
    ==
--
