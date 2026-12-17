::  /lib/paste-ui: the editor's pages, in sail
::
::    one page serves both routes: the editor above the list of pastes,
::    blank or holding one paste. app.js swaps the two panels in place
::    when a title is clicked, so the list stays put.
::
/<  pt  /lib/paste.hoon
|%
::  $item: a paste as the list shows it
::
+$  item  [dir=path title=@t =kind:pt when=@da live=?]
::  $form: what the editor holds. .new is a paste not yet saved, whose
::  address may still change.
::
+$  form  [new=? path=@t text=@t kind=@t]
::  +page: the editor page. .live is ~ for a paste never saved, else
::  whether eyre serves it; .items is the list below the editor.
::
++  page
  |=  [=form err=(unit @t) live=(unit ?) items=(list item)]
  ^-  @t
  %-  crip
  %+  weld  "<!doctype html>"
  %-  en-xml:html
  ;html
    ;head
      ;meta(charset "utf-8");
      ;meta(name "viewport", content "width=device-width, initial-scale=1");
      ;title: {?:(new.form "Paste" "Paste: {(trip path.form)}")}
      ;link(rel "icon", type "image/svg+xml", href "/grubbery/paste/icon.svg");
      ;link(rel "stylesheet", href "/grubbery/paste/app.css");
    ==
    ;body
      ;main
        ;+  (editor form err live)
        ;+  (listing items ?:(new.form ~ `path.form))
      ==
      ;script(src "/grubbery/paste/app.js");
    ==
  ==
::  +editor: the form, with any error and the paste's status above it
::
++  editor
  |=  [=form err=(unit @t) live=(unit ?)]
  ^-  manx
  =/  link=tape  (trip path.form)
  ;section#editor-panel.panel
    ;*  ?~  err  ~
        :_  ~
        ;p.notice.bad: {(trip u.err)}
    ;*  ?~  live  ~
        :_  ~
        ?.  u.live
          ;p.notice.warn: Saved, but not published: this address is taken or reserved.
        ;p.notice.good
          ;span: Live at
          ;a(href link): {link}
          ;+  (copy link)
        ==
    ;form#editor(method "post", action "/grubbery/paste/save")
      ;input(type "hidden", name "new", value ?:(new.form "1" "0"));
      ;input#kind(type "hidden", name "kind", value (trip kind.form));
      ;label.address
        ;span: Address
        ;+  ?:  new.form
              ;input#path(name "path", value link, required "", title "", spellcheck "false", autocomplete "off");
            ;input#path(name "path", value link, readonly "");
      ==
      ;textarea#text(name "text", spellcheck "false", required "", title "")
        ;+  ;/  (weld "\0a" (trip text.form))
      ==
      ;div.actions
        ;button.primary(type "submit"): Save
        ;span#detected.muted;
      ==
    ==
    ;*  ?:  new.form  ~
        :_  ~
        ;form.delete(method "post", action "/grubbery/paste/delete", data-confirm "Delete {link}? Its page goes offline at once.")
          ;input(type "hidden", name "path", value link);
          ;a.small.button(href "/grubbery/paste", data-route ""): New paste
          ;button.small.danger(type "submit"): Delete
        ==
  ==
::  +listing: every paste, newest first, the one in the editor marked
::
++  listing
  |=  [items=(list item) current=(unit @t)]
  ^-  manx
  ;section#pastes.panel
    ;+  ?~  items
          ;p.muted: Nothing published yet.
        ;table
          ;thead
            ;tr
              ;th: Title
              ;th: Address
              ;th;
              ;th: Type
              ;th: Modified
            ==
          ==
          ;tbody
            ;*  %+  turn  items
                |=  =item
                (row item =(current `(url:pt dir.item)))
          ==
        ==
  ==
::  +row: one paste in the list. its title opens it in the editor.
::
++  row
  |=  [=item here=?]
  ^-  manx
  =/  link=tape  (trip (url:pt dir.item))
  ;tr(class ?:(here "current" ""))
    ;td
      ;a(href (trip (edit-url dir.item)), data-route ""): {(trip title.item)}
    ==
    ;td.address
      ;+  ?:  live.item
            ;span: {link}
          ;span.muted(title "not published: this address is taken or reserved"): {link}
    ==
    ;td.copy
      ;+  (copy link)
    ==
    ;td.kind: {(kind-name kind.item)}
    ;td.when: {(stamp when.item)}
  ==
::  +copy: a button that copies a paste's full url: a clipboard, then a tick
::
++  copy
  |=  link=tape
  ^-  manx
  ;button.copy(type "button", data-copy link, title "Copy URL", aria-label "Copy URL")
    ;svg.clip(viewBox "0 0 24 24", aria-hidden "true")
      ;rect(x "8", y "2", width "8", height "4", rx "1");
      ;path(d "M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2");
    ==
    ;svg.tick(viewBox "0 0 24 24", aria-hidden "true")
      ;path(d "M20 6 9 17l-5-5");
    ==
  ==
::  +edit-url: the editor for the paste stored in .dir
::
++  edit-url
  |=  dir=path
  ^-  @t
  (cat 3 '/grubbery/paste/edit' ?~(dir '' (spat dir)))
::  +kind-name: a tag as the list names it
::
++  kind-name
  |=  =kind:pt
  ^-  tape
  ?-  kind
    %text  "Text"
    %html  "HTML"
    %mark  "Markdown"
  ==
::  +stamp: a date as 2026-12-17 14:05, in utc
::
++  stamp
  |=  da=@da
  ^-  tape
  =/  d=date  (yore da)
  "{(a-co:co y.d)}-{(two m.d)}-{(two d.t.d)} {(two h.t.d)}:{(two m.t.d)}"
::  +two: a number below 100 in two digits
::
++  two
  |=  n=@ud
  ^-  tape
  ?:  (lth n 10)  ['0' (a-co:co n)]
  (a-co:co n)
--
