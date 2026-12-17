# STATUS.md

_Last updated: 2026-12-17_

## Needs April

- Review and merge the docs PR and the steps 1–2 PR.
- Connect Xcode Cloud + TestFlight on the Mac (steps in `docs/xcode-cloud-setup.md`), install the test app, and try it with her.
- Then report: how well did it understand her? (This clears the step 3 STOP.)

## Step 1: Repo skeleton (in review)

- [x] `BBBS.xcodeproj` with shared scheme `BBBS`, bundle ID `com.lihallc.bbbs`, iOS 17+
- [x] Placeholder app icon (original black sheep)
- [ ] Xcode Cloud build passes (not verified until it does)

## Step 2: Bare speech test app (in review)

- [x] Tap, listen with Apple speech recognition (on-device when supported), show what it heard, read it back
- [x] Language in one place: `AppConfig.languageCode`
- [x] No audio saved; transcripts shown only for this run, not stored
- [x] Click-by-click Xcode Cloud + TestFlight steps
- [ ] Runs on April's device via TestFlight

## Step 3: STOP

Waiting for April's report on how well recognition understood her.

## Step 4: AI answers + memory, then sheep, widget, parent page (not started)

AI answers + child memory:
- [ ] Check AI provider's official rules for apps used by children under 13; show April the source
- [ ] Cloudflare Worker: key in secrets only, protected from strangers, daily limit, keeps nothing
- [ ] Answers: 2–3 sentences for a 4-year-old + ONE off-screen follow-up; says it's an AI if asked; "I don't know" when unsure; never "your friend"
- [ ] Scary/medical/grown-up topics: gentle, honest, short, then "let's ask Mom or Dad"
- [ ] Save question, answer, date, auto category on device only
- [ ] Child note on device: basics, last 10 Q&A, interests (2-session rule, max 20)
- [ ] Name never sent: `{child}` placeholder, filled in locally before speaking
- [ ] On-device stripping of names, phone numbers, addresses, schools (limits in CLAUDE.md)
- [ ] Interest blocklist: health, upsetting events, family matters, other children's names
- [ ] Memory used lightly: max one callback per answer, never recited
- [ ] Test: moon today → "why does it follow us?" tomorrow connects to the moon

Then:
- [ ] Full-screen sheep: sleeping, listening, thinking, talking. No text or menus for her
- [ ] Large Home Screen widget; tap opens app and starts listening
- [ ] Parent page behind a parent gate: history, view/edit/delete memory, "Forget everything"

## Done when

She taps the sheep 10 times in one week without April suggesting it.
