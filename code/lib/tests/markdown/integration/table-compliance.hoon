::  tests/markdown/integration/test-table-compliance: urbit-markdown's own tests at 75f6922,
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
  ++  test-table-validation  |.
    ;:  weld
      %+  expect-eq
        !>(~)
        !>((rust "Header | Other\0a---\0a" table:leaf:de:md))
      %+  expect-eq
        !>(~)
        !>((rust "Header | Other\0a-- | ---\0a" table:leaf:de:md))
      %+  expect-eq
        !>(~)
        !>((rust "Header\0a--- | ---\0a" table:leaf:de:md))
    ==
  ::
  ++  test-table-normalization  |.
    %+  expect-eq
      !>("<table><thead><tr><th align=\"\">Name</th><th align=\"center\">Detail</th><th align=\"right\">Code</th></tr></thead><tbody><tr><td align=\"\">only</td><td align=\"center\">two</td><td align=\"right\"></td></tr><tr><td align=\"\">pipes</td><td align=\"center\"><em>a | b</em></td><td align=\"right\"><code>c | d</code></td></tr><tr><td align=\"\">extra</td><td align=\"center\">two</td><td align=\"right\">three</td></tr></tbody></table>")
      !>  %-  en-xml:html  %-  table:leaf:sail-en:md
        %-  scan  :-  "Name | Detail | Code\0a--- | :---: | ---:\0aonly | two\0apipes | *a \\| b* | `c \\| d`\0aextra | two | three | ignored\0a"
        table:leaf:de:md
  ::
  ++  test-table-roundtrip  |.
    =/  parsed
      %-  scan  :-  "A | B\0a--- | ---\0a*a \\| b* | `c \\| d`\0a"
      table:leaf:de:md
    =/  encoded  (table:leaf:en:md parsed)
    ;:  weld
      %+  expect-eq  !>(%.y)  !>(?=(^ (find "\\|" encoded)))
      %+  expect-eq  !>(%.y)  !>(?=(^ (rust encoded table:leaf:de:md)))
    ==
--
