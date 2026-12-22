::  /lib/pail-ui: the web app's pages, in sail
::
::    a page is one directory of the store, one item, or the settings.
::    the pages only read: app.js does the writing, through the S3
::    endpoint at /pail, the same path every other client takes.
::
/<  pl  /lib/pail.hoon
/<  fi  /lib/feather-icons.hoon
|%
::  $item: a stored file as a page shows it. .names are its grub names
::  under /objects, and .top its first lines, if it is text.
::
+$  item  [names=path key=@t type=@t size=@ud when=@da open=? top=(unit @t)]
::  $shot: a cell of a collection's picture: an item, or four items of a
::  collection inside it. a picture has four cells, or one that fills it.
::
+$  shot  (each item (list item))
::  $tile: a collection as its parent shows it
::
+$  tile  [names=path count=@ud shots=(list shot) open=?]
::  $link: how an item is shared: its plain url and whether eyre caches
::  it, or presigned urls, each with how long it lasts
::
+$  link  (each [url=@t live=?] (list [label=tape url=@t]))
::  +regions: the names offered for the region. only the signature reads
::  it, but some clients refuse a name AWS does not use.
::
++  regions
  ^-  (list @t)
  :~  'us-east-1'  'us-east-2'  'us-west-1'  'us-west-2'
      'eu-west-1'  'eu-west-2'  'eu-central-1'
      'ap-southeast-1'  'ap-northeast-1'
  ==
::  +document: a page of the app: its header .bar, then .body
::
++  document
  |=  [title=tape bar=marl body=marl]
  ^-  @t
  %-  crip
  %+  weld  "<!doctype html>"
  %-  en-xml:html
  ;html
    ;head
      ;meta(charset "utf-8");
      ;meta(name "viewport", content "width=device-width, initial-scale=1");
      ;title: {title}
      ;link(rel "icon", type "image/svg+xml", href "/grubbery/pail/icon.svg");
      ;link(rel "stylesheet", href "/grubbery/pail/app.css");
    ==
    ;body
      ;header
        ;*  bar
      ==
      ;main
        ;*  body
      ==
      ;script(src "/grubbery/pail/app.js");
    ==
  ==
::  +owner-bar: the owner's header: where this is, and the settings
::
++  owner-bar
  |=  here=path
  ^-  marl
  :~  ;nav.crumbs
        ;*  (crumbs here)
      ==
      ;a.button(href "/grubbery/pail/settings"): Settings
  ==
::  +guest-bar: a guest's header: .up is the public collections on the way
::  down to this page, and the page itself
::
++  guest-bar
  |=  up=(list path)
  ^-  marl
  :_  ~
  ;nav.crumbs
    ;*  %+  turn  up
        |=  at=path
        ^-  manx
        ;a(href (trip (in-url at))): {(trip (de-name:pl (rear at)))}
  ==
::  +crumbs: Pail, then each collection down to .here. each is a drop
::  target, so an item can be moved up.
::
++  crumbs
  |=  here=path
  ^-  marl
  :-  ;a(href "/grubbery/pail", data-dir ""): Pail
  =|  at=path
  |-  ^-  marl
  ?~  here  ~
  =.  at  (snoc at i.here)
  :-  ;a(href (trip (in-url at)), data-dir (trip (dir-key at))): {(trip (de-name:pl i.here))}
  $(here t.here)
::  +browse: one collection: its collections as tiles, then its items,
::  newest first, after a card for uploading files and making a
::  collection. files dropped anywhere
::  below the header land here. the top has no default to set, so no
::  share form.
::
++  browse
  |=  [here=path tiles=(list tile) items=(list item) open=?]
  ^-  @t
  =/  key=tape  (trip (dir-key here))
  =/  title=tape  ?~(here "Pail" (dir-name here))
  %^  document  title  (owner-bar here)
  :~  ;section.bar
        ;*  ?~(here ~ [(default-form open here) ~])
      ==
      ;p#status.muted;
      ;div.grid
        ;div#drop.card.drop(data-here key)
          ;div.picks
            ;label.button
              ;span: Upload files
              ;input#pick(type "file", multiple "");
            ==
            ::  the camera, on a phone. `capture` asks for the rear lens
            ::  directly rather than the chooser, and a desktop that has
            ::  no camera ignores it and picks an image file instead.
            ;label.button.shoot
              ;span: Take photo
              ;input#snap(type "file", accept "image/*", capture "environment");
            ==
            ;button#new-collection(type "button"): New collection
          ==
        ==
        ;*  (turn tiles tile-card)
        ;*  (turn items item-card)
      ==
  ==
::  +guest: a public collection as anyone with its link sees it. .tiles and
::  .items hold only what is public. the page takes no uploads, and each
::  item opens as the file itself.
::
++  guest
  |=  [up=(list path) tiles=(list tile) items=(list item)]
  ^-  @t
  %^    document
      (trip (de-name:pl (rear (rear up))))
    (guest-bar up)
  :_  ~
  ?:  &(=(~ tiles) =(~ items))
    ;p.muted: Nothing here is public yet.
  ;div.grid
    ;*  (turn tiles guest-tile)
    ;*  (turn items guest-card)
  ==
::  +default-form: whether new items in a collection start public, with
::  a button that flips it
::
++  default-form
  |=  [open=? here=path]
  ^-  manx
  ;form.share(method "post", action "/grubbery/pail/share")
    ;input(type "hidden", name "dir", value (trip (rap 3 (join '/' here))));
    ;input(type "hidden", name "back", value (trip (in-url here)));
    ;input(type "hidden", name "open", value ?:(open "0" "1"));
    ;span.muted: {?:(open "New items here are public, and anyone with the link can see this page." "New items here are private.")}
    ;button.small(type "submit"): {?:(open "Make private" "Make public")}
  ==
::  +tile-card: a collection with its actions, which sit beside the link, as
::  a link may not hold a button
::
++  tile-card
  |=  =tile
  ^-  manx
  =/  key=tape  (trip (dir-key names.tile))
  ;div.card.collection(data-dir key)
    ;+  (tile-face tile)
    ;div.actions
      ;*  ?.  open.tile  ~
          [(copy-icon (trip (in-url names.tile))) ~]
      ;button.icon.danger(type "button", data-delete key, title "Delete", aria-label "Delete")
        ;+  (make:fi 'trash-2')
      ==
    ==
  ==
::  +guest-tile: a public collection inside the one a guest is looking at
::
++  guest-tile
  |=  =tile
  ^-  manx
  ;div.card.collection
    ;+  (tile-face tile)
  ==
::  +tile-face: a collection's picture, name and count, linked to its page
::
++  tile-face
  |=  =tile
  ^-  manx
  ;a.open(href (trip (in-url names.tile)))
    ;div.shots
      ;*  %+  turn  shots.tile
          |=  =shot
          ^-  manx
          ?-    -.shot
              %&  (preview p.shot |)
              %|
            ;div.shots
              ;*  (turn p.shot |=(=item (preview item |)))
            ==
          ==
    ==
    ;div.label
      ;span.name: {(trip (de-name:pl (rear names.tile)))}
      ;span.muted: {(count-text count.tile)}
    ==
  ==
::  +item-card: one item in the grid, with its actions as icons
::
++  item-card
  |=  =item
  ^-  manx
  ;div.card.item(draggable "true", data-key (trip key.item))
    ;a.thumb(href (trip (item-url names.item)))
      ;+  (preview item |)
    ==
    ;+  (item-label item)
    ;div.actions
      ;*  ?.  open.item  ~
          [(copy-icon (trip (key-path:pl key.item))) ~]
      ;+  (download-icon item)
      ;button.icon.danger(type "button", data-delete (trip key.item), title "Delete", aria-label "Delete")
        ;+  (make:fi 'trash-2')
      ==
    ==
  ==
::  +guest-card: one public item as a guest sees it
::
++  guest-card
  |=  =item
  ^-  manx
  =/  src=tape  (trip (key-path:pl key.item))
  ;div.card.item
    ;a.thumb(href src)
      ;+  (preview item |)
    ==
    ;+  (item-label item)
    ;div.actions
      ;+  (copy-icon src)
      ;+  (download-icon item)
    ==
  ==
::  +item-label: an item's name and size, under its picture
::
++  item-label
  |=  =item
  ^-  manx
  =/  name=tape  (trip (de-name:pl (rear names.item)))
  ;div.label
    ;span.name(title name): {name}
    ;span.muted: {(size-text size.item)}
  ==
::  +copy-icon: a button that copies a link
::
++  copy-icon
  |=  url=tape
  ^-  manx
  ;button.icon(type "button", data-copy url, title "Copy link", aria-label "Copy link")
    ;+  (make:fi 'link')
  ==
::  +download-icon: a link that saves an item under its own name
::
++  download-icon
  |=  =item
  ^-  manx
  =/  name=tape  (trip (de-name:pl (rear names.item)))
  ;a.button.icon(href (trip (key-path:pl key.item)), download name, title "Download", aria-label "Download")
    ;+  (make:fi 'download')
  ==
::  +preview: an item as a picture, a player, its first lines, or a badge
::  of its type. .big is the detail page's, with controls. app.js turns a
::  pdf's badge into a picture of its first page, or when .big into the
::  browser's viewer.
::
++  preview
  |=  [=item big=?]
  ^-  manx
  =/  src=tape  (trip (key-path:pl key.item))
  ?-    (kind:pl type.item)
      %image
    ;img(src src, loading "lazy", alt "");
  ::
      %video
    ?:  big
      ;video(src src, controls "", preload "metadata");
    ;video(src src, muted "", preload "metadata");
  ::
      %audio
    ?:  big
      ;audio(src src, controls "");
    ;span.badge: audio
  ::
      %pdf
    ?:  big
      ;span.badge(data-view src): pdf
    ;span.badge(data-pdf src): pdf
  ::
      %other
    ?:  |(big ?=(~ top.item))
      ;span.badge: {(badge item)}
    ;pre.text(aria-hidden "true"): {(trip u.top.item)}
  ==
::  +detail: one item: a large preview, what it is, who can see it, its
::  link, and moving or deleting it
::
++  detail
  |=  [=item =link dirs=(list path)]
  ^-  @t
  =/  name=tape  (trip (de-name:pl (rear names.item)))
  =/  src=tape  (trip (key-path:pl key.item))
  =/  here=path  (snip names.item)
  %^  document  name  (owner-bar here)
  :~  ;section.detail
        ;div.stage
          ;+  (preview item &)
        ==
        ;div.facts
          ;h1: {name}
          ;dl
            ;dt: Size
            ;dd: {(size-text size.item)}
            ;dt: Added
            ;dd: {(stamp when.item)}
            ;dt: Type
            ;dd: {(trip type.item)}
          ==
          ;h2: Who can see this
          ;form.share(method "post", action "/grubbery/pail/share")
            ;input(type "hidden", name "key", value (trip key.item));
            ;input(type "hidden", name "back", value (trip (item-url names.item)));
            ;input(type "hidden", name "open", value ?:(open.item "0" "1"));
            ;span: {?:(open.item "Anyone with the link." "Only you.")}
            ;button.small(type "submit"): {?:(open.item "Make private" "Let anyone with the link see it")}
          ==
          ;h2: Link
          ;+  (link-block link)
          ;div.buttons
            ;a.button(href src, download name): Download
            ;button.danger(type "button", data-delete (trip key.item), data-back (trip (in-url here))): Delete
          ==
          ;h2: Move to
          ;form#move(data-key (trip key.item))
            ;select#move-to
              ;*  %+  turn  dirs
                  |=  d=path
                  ^-  manx
                  ;option(value (trip (dir-key d))): {(dir-name d)}
            ==
            ;button.small(type "submit"): Move
          ==
        ==
      ==
  ==
::  +link-block: the item's link: plain when it is public, presigned when
::  it is not
::
++  link-block
  |=  =link
  ^-  manx
  ?-    -.link
      %&
    ;div.links
      ;code: {(trip url.p.link)}
      ;button.small(type "button", data-copy (trip url.p.link)): Copy
      ;+  ?:  live.p.link
            ;span.muted: Served from the cache.
          ;span.muted: Served by the app on each request.
    ==
  ::
      %|
    ?~  p.link
      ;p.muted: Make an access key in Settings to share a private link.
    ;div.links
      ;span.muted: Copy a private link that lasts
      ;*  %+  turn  p.link
          |=  [label=tape url=@t]
          ^-  manx
          ;button.small(type "button", data-copy (trip url)): {label}
    ==
  ==
::  +settings: what an S3 client asks for, the region, and the keys
::
++  settings
  |=  [origin=@t region=@t keys=(list access:pl)]
  ^-  @t
  %^  document  "Pail settings"  (owner-bar ~)
  :~  ;section.panel
        ;h2: Connect an S3 client
        ;p.muted: Use path-style addressing: forcePathStyle in the AWS SDKs, --s3-force-path-style in rclone.
        ;dl.creds
          ;dt: Endpoint
          ;dd
            ;code: {(trip origin)}
            ;button.small(type "button", data-copy (trip origin)): Copy
          ==
          ;dt: Bucket
          ;dd
            ;code: {(trip bucket:pl)}
          ==
          ;dt: Region
          ;dd
            ;form.inline(method "post", action "/grubbery/pail/settings")
              ;select(name "region")
                ;*  %+  turn  regions
                    |=  r=@t
                    ^-  manx
                    ?:  =(r region)
                      ;option(value (trip r), selected ""): {(trip r)}
                    ;option(value (trip r)): {(trip r)}
              ==
              ;button.small(type "submit"): Save
            ==
          ==
        ==
      ==
      ;section.panel
        ;h2: Access keys
        ;table
          ;thead
            ;tr
              ;th: Access key ID
              ;th: Secret access key
              ;th: Prefix
              ;th: Rights
              ;th;
            ==
          ==
          ;tbody
            ;*  (turn keys key-row)
          ==
        ==
        ;form.inline.add(method "post", action "/grubbery/pail/key")
          ;input(type "hidden", name "action", value "new");
          ;input(name "prefix", placeholder "prefix, as photos/ (empty for all)");
          ;label
            ;input(type "checkbox", name "write", value "1", checked "");
            ;span: may write
          ==
          ;button.small(type "submit"): Add key
        ==
      ==
  ==
::  +key-row: one access key, its secret hidden until asked for
::
++  key-row
  |=  =access:pl
  ^-  manx
  ;tr
    ;td
      ;code: {(trip id.access)}
      ;button.small(type "button", data-copy (trip id.access)): Copy
    ==
    ;td
      ;details
        ;summary: Show
        ;code: {(trip secret.access)}
        ;button.small(type "button", data-copy (trip secret.access)): Copy
      ==
    ==
    ;td: {?:(=('' prefix.access) "everything" (trip prefix.access))}
    ;td: {?:(write.access "read and write" "read")}
    ;td
      ;form(method "post", action "/grubbery/pail/key", data-confirm "Revoke {(trip id.access)}? Clients using it stop working.")
        ;input(type "hidden", name "action", value "revoke");
        ;input(type "hidden", name "id", value (trip id.access));
        ;button.small.danger(type "submit"): Revoke
      ==
    ==
  ==
::
::  urls and words
::
::  +in-url: a collection's page
::
++  in-url
  |=  names=path
  ^-  @t
  ?~  names  '/grubbery/pail'
  (cat 3 '/grubbery/pail/in' (url-path names))
::  +item-url: an item's page
::
++  item-url
  |=  names=path
  ^-  @t
  (cat 3 '/grubbery/pail/item' (url-path names))
::  +url-path: names as a url spells them: percent-encoded, like the same
::  file's url under /pail. a grub name is a knot, which has no capitals,
::  so its own spelling of Cat.jpg is ~43at.jpg.
::
++  url-path
  |=  names=path
  ^-  @t
  (rap 3 (turn names |=(n=@ta (cat 3 '/' (aws-encode:pl (de-name:pl n))))))
::  +dir-key: the S3 prefix of a collection, ending in /, or '' at the top
::
++  dir-key
  |=  names=path
  ^-  @t
  ?~  names  ''
  (cat 3 (names-key:pl names) '/')
::  +dir-name: a collection as people read it
::
++  dir-name
  |=  names=path
  ^-  tape
  ?~  names  "Pail"
  (trip (rap 3 (join ' / ' (turn names de-name:pl))))
::  +badge: what a file with no preview shows: its extension
::
++  badge
  |=  =item
  ^-  tape
  =/  parts=(list @t)  (split-on:pl (de-name:pl (rear names.item)) '.')
  ?:  (lth (lent parts) 2)  "file"
  (trip (rear parts))
::  +count-text: 1 item, 2 items
::
++  count-text
  |=  n=@ud
  ^-  tape
  ?:  =(1 n)  "1 item"
  "{(a-co:co n)} items"
::  +size-text: a size in bytes, as people read it
::
++  size-text
  |=  n=@ud
  ^-  tape
  ?:  (lth n 1.024)  "{(a-co:co n)} B"
  =/  units=(list tape)  ~["KB" "MB" "GB" "TB"]
  =/  base=@ud  1.024
  |-  ^-  tape
  ?:  |(?=([* ~] units) (lth n (mul base 1.024)))
    =/  tenths=@ud  (div (mul n 10) base)
    "{(a-co:co (div tenths 10))}.{(a-co:co (mod tenths 10))} {(head units)}"
  $(units (tail units), base (mul base 1.024))
::  +stamp: a date as 2026-12-17 14:05, in utc
::
++  stamp
  |=  da=@da
  ^-  tape
  =/  d=date  (yore da)
  "{(a-co:co y.d)}-{(two:pl m.d)}-{(two:pl d.t.d)} {(two:pl h.t.d)}:{(two:pl m.t.d)}"
--
