# CLAUDE.md

**Baa Baa Black Sheep** ("BBBS"): a native iOS app (SwiftUI + WidgetKit) for April's 4-year-old daughter. She taps a sheep, asks a question out loud, and hears an answer.

Private, family only. No accounts, payments, audio recordings, or App Store release.

## How we work

- April works in short gaps, mostly from her phone by voice. Do as much as possible without her. Ask one question at a time, in plain words.
- One thread at a time: everything shares this repo.
- Small pull requests. Each PR body has a 2-line summary and "What to test".
- Claude runs on Linux and **cannot compile iOS**. Never claim the app builds until Xcode Cloud passes. If a build fails, ask April for the error log.
- Keep a valid, committed `BBBS.xcodeproj` with **shared schemes** (`xcshareddata/xcschemes`). The project uses Xcode 16 synchronized folders, so new files in `BBBS/` are picked up without editing `project.pbxproj`.
- Keep CLAUDE.md and STATUS.md current: what's done, what's next, what needs April.

## Version 1 scope

1. Large Home Screen widget showing an **original** black sheep. One tap opens the app and it starts listening right away.
2. One full-screen sheep with sleeping, listening, thinking and talking states. No text or menus for the child.
3. Apple's built-in speech recognition (`Speech`, on-device when supported) and text-to-speech (`AVSpeechSynthesizer`). English first; the language is one setting (`AppConfig.languageCode`). **Hands-free:** tap once, then she just talks; it listens again after each answer and stops when she goes quiet or after a few turns (April, 2026-12-17: tapping per question won't work for a 4-year-old).
4. Answers: 2–3 short sentences for a 4-year-old, then ONE follow-up that sends her off the screen ("Can you find the moon tonight?"). Never push her to keep chatting.
5. Save question, answer, date and auto category as text **on the device only**. Never save audio. Show them on a simple page behind a parent gate.
6. Child memory (spec below).

**Done when:** she taps the sheep 10 times in one week without April suggesting it.

## Not now (push back if April asks early)

Choosing voices, weekly report, accounts, payments, App Store release.

## Build order

1. Repo skeleton, bundle ID `com.lihallc.bbbs`.
2. Bare test app: tap, listen, show what it heard, read it back. Tests whether recognition understands a 4-year-old. Then click-by-click steps for Xcode Cloud + TestFlight on April's Mac.
3. **STOP** until April reports how well it understood her.
4. AI answers with memory, then sheep states, then widget, then the parent page.

Do not start a step until the STOP before it is cleared by April.

## AI

- The app calls the AI through a small **Cloudflare Worker**. The API key lives only in Worker secrets, never in the app or repo.
- Protect the Worker so strangers can't use it (shared secret header from the app at minimum) and add a daily request limit.
- Before choosing a provider, check its current official rules on apps for children under 13 and show April the source.
- Provider check (2026-12-17):
  - **Anthropic (Claude), fallback path, built and merged but not rolled out:** [guidelines for organizations serving minors](https://support.claude.com/en/articles/9307344-responsible-use-of-anthropic-s-models-guidelines-for-organizations-serving-minors) require safeguards (content filtering, AI disclosure, COPPA compliance), no special retention approval. Only text is sent; her voice stays on the phone.
  - **OpenAI Realtime voice: ON in parent-speaks mode (April, 2026-12-29).** April asks, the child listens. OpenAI's [under-18 guidance](https://developers.openai.com/api/docs/guides/safety-checks/under-18-api-guidance) says not to process personal data of children under 13 without Zero Data Retention. ZDR was requested 2026-12-17 under Liha LLC and is **not approved yet**, so the child must not talk to it herself. That parent-speaks use is fine without ZDR is our reading; the guidance doesn't cover it. The open mic can still pick up a child nearby: the app says so on screen and never claims to prevent it. Switches: `REALTIME_ENABLED` in `worker/wrangler.toml` and `AppConfig.useRealtimeVoice`. Don't add the widget or child-facing sheep on top of live voice until April confirms ZDR (platform.openai.com > Settings > Organization > Data controls > Data Retention must show the ZDR option itself).
  - Hold-to-talk was rejected by April (too hard). One tap starts, another tap ends.
  - No red on the screen (April, 2026-12-29: not friendly for a child). Use the icon colors (`Palette`): the mic being live shows as a glowing sun button plus a "Microphone is ON" badge.
  - How live voice works: the app opens a WebSocket to the Worker's `GET /realtime` (X-App-Token); the Worker opens one to OpenAI (`gpt-realtime-2.1`) with `OPENAI_API_KEY`, sends the kid-safe `session.update` itself, and relays only audio/cancel events from the app, so the app can't change the instructions. Semantic VAD, voice processing (echo cancel), barge-in, mic opens only after `session.updated`, closes after 15 s of quiet, 5 min, a tap, or leaving the app. Name stripping can't apply to live audio, so the voice never asks for personal details.
  - **Sheep name, child info, saved conversations (April, 2026-12-30: asked for these now, ahead of the build order):**
    - The app sends `ChildNote` (sheep name, age, languages, loves, up to 10 facts April types) as base64 JSON in the `X-Child-Note` header of `/realtime`. The Worker cleans it (`note.ts`) and adds it to the instructions as background that never overrides the safety rules. `Privacy.scrub` takes listed name, phone, address and school names out first.
    - **Child's name (April, 2026-12-30: the sheep should call her by name).** The parent area has a name field and a "The sheep can say it" switch. The live voice can only say a name OpenAI receives, so when the switch is on the name goes in `X-Child-Note`. Empty name or switch off sends nothing. A name typed before the switch existed stays off until April turns it on. A child's name is personal data under OpenAI's under-13 guidance, so recommend a nickname until ZDR is approved. `/answer` still uses `{child}` and never gets the name.
    - Past conversations are **not** sent to the live voice while ZDR is pending. Only the typed note is.
    - Questions come back as text through `gpt-transcribe`, turned on in a second `session.update` so a rejection can't break the voice. `TranscriptBuilder` matches them to answers by id.
    - Conversations are text on the phone only (`ConversationStore`), with favorites. Parent area is behind a multiplication question.
- The Worker lives in `worker/` (Cloudflare Workers, TypeScript). `POST /answer` with header `X-App-Token`; body `{question, note}`; returns the answer JSON below. Model `claude-opus-5-5`, effort `low`, server-side refusal fallback on.
- Never send her school or location. Her name goes only to the live voice, and only when April shares it (below).

## Safety

- Says it's an AI if asked. Says "I don't know" when unsure. Never claims to be her friend.
- Scary, medical or grown-up topics: a short, gentle, honest answer, then "let's ask Mom or Dad."

## Step 4: AI answers + child memory

### Answer format

The Worker returns JSON: `{ "answer": "...", "followUp": "...", "category": "space", "topic": "moon" | null }`. `answer` is 2–3 short sentences; `followUp` is one off-screen activity; `category` feeds the saved history; `topic` feeds interests (below).

### Child memory ("child note")

The app keeps one small child note **on the device only** (a JSON file in Application Support, marked excluded from iCloud backup). It has three parts:

1. **Basics** (parent types them in): age, languages, things she loves.
2. **Recent**: her last 10 questions and answers, kept across days, so follow-ups like "that moon thing" work.
3. **Interests**: topics added automatically, at most 20.

**What gets sent with each question:** the whole note is tiny, so send basics + recent 10 + interests with every question. No relevance filtering in v1.

**Interest rules**
- A session = questions with less than 30 minutes between them. A gap of 30+ minutes starts a new session.
- A topic is a *candidate* the first time it appears. It becomes an *interest* only after it shows up in 2 different sessions.
- Max 20 interests. When full, drop the one seen least recently.
- Never save as interests: health or body/medical, upsetting events (death, accidents, scary news), family matters, or other children's names. The prompt tells the AI to return `topic: null` for these, and the app also checks a local blocklist before saving.

**Privacy rules**
- The Worker is a pass-through. It must not store the note, the question or the answer: no KV/D1/R2 writes, no `console.log` of request or response bodies, and Workers Logs/observability must not capture bodies. (The daily limit counter stores only a count.)
- **Never send her name on the text path (`/answer`).** The live voice is the one exception, when April shares it (see AI above). Before sending, the app replaces her name with `{child}` in the question and in the recent history. The AI is told to write `{child}` whenever it would use her name. The app fills in the real name locally just before speaking and displaying. History is stored with `{child}`.
- **Strip personal details before sending** (on device, after speech recognition, before the request leaves): known names (her name, plus names the parent lists: siblings, friends, teacher, school), phone numbers, street addresses, school names. Replace with neutral words like "a friend", "a school", "a phone number" so the question still makes sense. See the limits below.

**How the AI uses memory**
- At most one callback to memory per answer, and only when it helps the answer (for example, linking "why does it follow us?" to yesterday's moon question).
- Never recite what it knows ("I remember you like dinosaurs, the moon, and…"). Exception: asked directly ("What do I like?"), it answers from the note (April, 2026-12-30).

**Parent page** (behind the parent gate)
- View, edit and delete every item: each basic, each saved Q&A, each interest (and candidates).
- One "Forget everything" button: clears the whole note **and** the question history. Confirm once before clearing.

**Acceptance test**
- Day 1: she asks about the moon.
- Day 2: she asks "why does it follow us?" without saying "moon". The answer must be about the moon following the car, with at most one light callback.
- Also check: a request captured at the Worker contains `{child}`, never her real name, and the Worker logs show no bodies.

### Limits of name/address stripping (tell April; keep in docs)

Stripping is best effort. It catches the predictable cases, not all of them.

- **Speech recognition can see everything first.** The app asks for on-device recognition (`requiresOnDeviceRecognition`) when the device supports it for the language. Where it doesn't, Apple's servers receive her audio before any stripping runs. Stripping only protects what goes to the Worker and the AI.
- **Unknown names slip through.** Names the parent listed are caught reliably. A new friend's name she has never mentioned is hard to spot: recognition capitalization is unreliable, and many names are also ordinary words (Rose, Sky, Hope, Jordan, Bean).
- **Misheard words.** If recognition spells a listed name wrong ("Kloey" for "Chloe"), the exact match misses it. Light fuzzy matching helps but will not catch everything.
- **Spoken numbers.** "Five five five, one two three four" may arrive as words, not digits. The phone check must handle number words, and still misses unusual phrasing.
- **Vague places.** "Next to the big red church on Maple" is not a clean address pattern. Street number + street word is caught; descriptions of where she lives often are not.
- **Schools.** "X Elementary/School/Preschool/Academy" is caught. A school she calls only by a nickname is not, unless the parent lists it.
- **Indirect details.** Her teacher's description, her street's landmark, her dad's job: none are caught.
- **Wrong hits.** Stripping may sometimes remove a harmless word that looks like a name, making an answer a little vaguer.
- **The AI provider still receives the stripped text**, under that provider's retention policy.

Net: listed names, phone numbers, and standard addresses are stripped reliably. Everything else is reduced, not guaranteed.
