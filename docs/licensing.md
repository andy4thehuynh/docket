# Licensing — Couchbase Lite Enterprise vs Community

## What we're using and under what terms

This app depends on **Couchbase Lite Enterprise Edition** (SPM package
`couchbase-lite-swift-ee`, pinned 4.0.1). Enterprise Edition is free to use
under Couchbase's **development/evaluation license**: pre-production
development, testing, and evaluation — which covers this project's current
reality of personal, non-production use on my own devices, syncing with my
own self-hosted Sync Gateway.

**The boundary:** *productive use* ends the free ride. Shipping the app to
other people (App Store or TestFlight distribution beyond personal testing),
running it as a service, or any commercial deployment means either:

1. a **paid Couchbase EE subscription**, or
2. dropping to **Community Edition (CE)** — free, Apache 2.0-licensed, fewer
   features.

The same boundary applies server-side to Sync Gateway (also shipped in EE and
CE editions) — evaluate the whole pipeline, not just the app, before any
public release. See `app-store-distribution.md`.

## The CE fallback path (deliberately kept trivial)

Everything in this codebase is **edition-agnostic by policy**:

- The only EE artifact is the *package URL*. CE ships the identical
  `CouchbaseLiteSwift` product from the `couchbase/couchbase-lite-ios`
  repository. Switching editions = replacing the package dependency in Xcode
  (or the one `XCRemoteSwiftPackageReference` block in `project.pbxproj`).
  No import lines, no code, no schema changes.
- **No EE-only feature is part of the data contract.** The app uses plain
  documents, SQL++ queries, value indexes, and a vanilla WebSocket
  replicator — all CE features. Database encryption-at-rest, property-level
  encryption, certificate-pinning conveniences, and peer-to-peer sync (EE
  capabilities) are *not used*.
- **Delta sync** deserves a note: it's an EE *optimization* negotiated
  between an EE Couchbase Lite and an EE Sync Gateway — smaller payloads on
  the wire, zero API surface in this code. If it's active it's invisible;
  dropping to CE merely loses the optimization. This is the model for any
  future EE feature we adopt: it must be an isolated, documented optimization
  (this file + `couchbase-lite-notes.md`), never something the data contract
  or another client depends on.

## Practical rules going forward

1. New features must build on CE-available primitives unless explicitly
   flagged here as an EE-dependent optimization.
2. Any EE-dependent code gets isolated behind the data layer and documented
   in this file with its CE-degradation story.
3. Before any distribution beyond personal devices: re-read this file, pick
   lane (pay for EE or switch the package to CE), and do the same evaluation
   for Sync Gateway on the server.
