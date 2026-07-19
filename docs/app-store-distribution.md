# If Docket ever goes public — App Store distribution notes

Docket today is a personal tool on personal devices. This file is the honest
map of what changes if it's ever distributed to other people.

## Money and accounts

- **Apple Developer Program: $99/year.** Required for TestFlight and the App
  Store (the free personal team only signs 7-day builds for your own
  devices). One membership covers iOS, iPadOS, and macOS.
- **Couchbase licensing changes the moment distribution counts as productive
  use** — that's the EE development-license boundary. Either pay for EE or
  switch the app (and evaluate Sync Gateway) to Community Edition first.
  The switch is deliberately a one-line package change; see `licensing.md`.

## The review problem for self-hosted-backend apps (Guideline 2.1)

App Review runs the app on their devices, on their network. Docket's sync
backend is a Sync Gateway on a private tailnet — **reviewers can never reach
it**. Apps that appear to require an unreachable server get rejected under
Guideline 2.1 (App Completeness) — "we were unable to test the app's
features."

Docket's offline-first architecture is the way through, but it must be
*presented* deliberately:

- **The app must be obviously fully functional with no server.** It already
  is — local database, no login wall. Keep it that way: never gate first-run
  behavior behind sync settings.
- **Onboarding must frame sync as optional.** A first-run screen along the
  lines of "Works entirely on this device. Optionally sync with your own
  self-hosted server" — so the reviewer's path is the happy path.
- **Reviewer notes** (App Store Connect → App Review Information) should say
  exactly that: "All features work offline with local data. Sync is an
  optional feature for users who self-host Couchbase Sync Gateway; no demo
  server is provided because the app is fully testable without one."
- If review still balks, the fallback is a **demo Sync Gateway** exposed to
  the public internet for the review window — extra infrastructure, TLS, and
  a throwaway user; a real cost, so lead with the offline framing instead.

## Other checklist items that bite

- **Privacy**: App Privacy questionnaire in App Store Connect + a hosted
  privacy policy URL. Honest answer today: no data collected by the
  developer; user content syncs only to the user's own server.
- **Export compliance**: the app uses only standard TLS (Apple's and
  Couchbase's stock crypto) — the standard-encryption exemption applies, one
  dropdown at submission.
- **macOS distribution choice**: Mac App Store (sandboxed — already are), or
  direct download with Developer ID signing + notarization. Same $99
  membership covers both.
- **Screenshots/metadata** for three device classes; minor but real time.

## Sequence, if it ever happens

1. Decide the Couchbase edition (pay EE vs switch to CE) — app *and* Sync
   Gateway.
2. Join the Developer Program; move signing to the paid team.
3. Build the onboarding path that frames offline-first, plus privacy policy.
4. TestFlight with a few outside users first (same 2.1 dynamics, lower
   stakes, catches the review friction early).
5. Submit with thorough reviewer notes.
