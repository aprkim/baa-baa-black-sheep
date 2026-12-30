# STATUS.md

_Last updated: 2026-12-30_

## Needs April

- Child Safety Rules added to CLAUDE.md (2026-12-30). The current app and prompts do not fully follow them yet: approve the list of fixes before any code changes.
- Finish TestFlight: Archive + TestFlight Internal Testing post-action on the Default workflow, then install Baa Baa from TestFlight.
- Try it with her (~10 questions) and report how well it understood her. This clears the step 3 STOP.
- Start a new TestFlight build for the sheep name, child info and saved conversations.
- OpenAI Zero Data Retention: requested 2026-12-17, not approved yet. Until then only April talks to the live voice; the child listens.

## Step 1: Repo skeleton (done)

- [x] `BBBS.xcodeproj` with shared scheme `BBBS`, bundle ID `com.lihallc.bbbs`, iOS 17+
- [x] Placeholder app icon (original black sheep)
- [x] Xcode Cloud build passes (Build 1, commit 9907b95, Xcode 27.3, 2026-12-17)
- [x] Team set: Liha LLC
- [x] App Store Connect record "Baa Baa Black Sheep Q&A", internal TestFlight group "family"

## Step 2: Bare speech test app (merged; waiting on TestFlight install)

- [x] Tap, listen with Apple speech recognition (on-device when supported), show what it heard, read it back
- [x] Language in one place: `AppConfig.languageCode`
- [x] No audio saved; transcripts shown only for this run, not stored
- [x] Click-by-click Xcode Cloud + TestFlight steps
- [ ] Runs on April's device via TestFlight

## Step 3: STOP

Waiting for April's report on how well recognition understood her.

## Step 4: AI answers + memory, then sheep, widget, parent page (not started)

AI answers + child memory:
- [x] Check AI provider's official rules for apps used by children under 13; show April the source (Claude chosen; OpenAI voice on hold pending ZDR)
- [x] Hands-free conversation loop (tap once, then just talk)
- [x] Cloudflare Worker code: key in secrets only, app token, daily limit, keeps nothing (`worker/`)
- [x] App calls the Worker: parent setup screen (gear) stores Worker address, app password and her name in Keychain; name swapped for `{child}` before sending; last 10 Q&A kept in memory for follow-ups (not saved to disk yet)
- [x] OpenAI live voice: Worker relay (`/realtime`) + app client, back-and-forth, ON in parent-speaks mode; April confirmed it works on an iPhone (2026-12-29)
- [x] Sheep name + child info (age, languages, loves, facts) saved on the phone and used by the live voice (code; needs Worker deploy + TestFlight)
- [x] Live voice conversations saved as text on the phone, grouped by day, with favorites (code; same)
- [x] Optional child name or nickname the live voice can say, with an on/off switch (needs a TestFlight build)
- [x] Parent area behind a gate, with "Forget everything"
- [ ] OpenAI ZDR approved (needs April)
- [x] Worker connected to GitHub again (2026-12-30, root `worker`, no build command); merges to `main` should deploy it
- [ ] Answers: 2–3 sentences for a 4-year-old + ONE off-screen follow-up; says it's an AI if asked; "I don't know" when unsure; never "your friend"
- [ ] Scary/medical/grown-up topics: gentle, honest, short, then "let's ask Mom or Dad"
- [ ] Auto category for saved questions
- [ ] Child note: last 10 Q&A across days, interests (2-session rule, max 20). Basics are done.
- [ ] Name never sent: `{child}` placeholder, filled in locally before speaking
- [ ] On-device stripping of names, phone numbers, addresses, schools (limits in CLAUDE.md)
- [ ] Interest blocklist: health, upsetting events, family matters, other children's names
- [ ] Memory used lightly: max one callback per answer, never recited
- [ ] Test: moon today → "why does it follow us?" tomorrow connects to the moon

Then:
- [ ] Full-screen sheep: sleeping, listening, thinking, talking. No text or menus for her
- [ ] Large Home Screen widget; tap opens app and starts listening

## Done when

She taps the sheep 10 times in one week without April suggesting it.
