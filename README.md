# Groundwire Suite

Apps a groundwire ship installs from the jump, developed independently of
the kernel and of each other.

A suite app is an ordinary grubbery desk source: `code/bill.json` names the
nexuses installing it creates, `code/version.json` is the release tag a
following desk watches. Bump the version to release.

Right now the suite is the SPV wallet.

## Layout

    code/bill.json        which nexuses to create on install
    code/version.json     the release tag; bump to release
    code/nex/             the apps
    code/lib/             the libraries they use
    code/mar/             the marks they own
    code/man/             their readmes

The code tree is self-contained: every library an app imports ships here,
including ones the kernel also has. That is the model, not an oversight —
a guest desk resolves against its own `/code`, so distributing its whole
closure is what lets it release on its own schedule instead of the
kernel's. Content addressing means the shared copies cost nothing.

## Third-party code

The suite vendors two pieces of third-party JavaScript. Each license notice
travels in the file's own banner; they are recorded here too so a reader
finds them:

    qrcode.min.js   QRCode for JavaScript, davidshimjs/qrcodejs
                    https://github.com/davidshimjs/qrcodejs
                    MIT License, Copyright (c) 2012 davidshimjs
                    served by the wallet nexus at /qrcode.min.js

    pdf.js          PDF.js 6.5.438, the legacy minified build of pdfjs-dist
    pdf-worker.js   https://github.com/mozilla/pdf.js
                    Apache License 2.0, Copyright 2024 Mozilla Foundation
                    served by the pail nexus at /grubbery/pail/pdf.js and
                    /grubbery/pail/pdf-worker.js
