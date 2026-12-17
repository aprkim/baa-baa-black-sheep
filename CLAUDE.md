# CLAUDE.md

Private voice app for my daughter (TK age). She taps one big button, asks any question out loud, and the AI answers out loud at her level in 2–3 short sentences. Every question and answer is saved as text, and a weekly parent page shows what she's curious about plus one activity to do together.

Family only. No accounts, payments, audio recordings, or public launch. Scary, medical, or grown-up topics get a gentle, honest, short answer and a suggestion to ask Mom or Dad.

Done when she has asked 10 real questions in one week and the parent has read one weekly page.

## Build order

See STATUS.md. Do not start a step until the STOP before it is cleared by April.

## Step 4: AI answers + child memory

### Child memory ("child note")

The app keeps one small child note **on the device only** (IndexedDB or localStorage). It has three parts:

1. **Basics** (parent types them in): age, languages, things she loves.
2. **Recent**: her last 10 questions and answers, kept across days, so follow-ups like "that moon thing" work.
3. **Interests**: topics added automatically, at most 20.

**What gets sent with each question:** the whole note is tiny, so send basics + recent 10 + interests with every question. No relevance filtering in v1.

**Interest rules**
- The AI returns its answer as JSON: `{ "answer": "...", "topic": "moon" | null }`. `topic` is one short lowercase noun phrase, or null.
- A session = questions with less than 30 minutes between them. A new gap of 30+ minutes starts a new session.
- A topic is a *candidate* the first time it appears. It becomes an *interest* only after it shows up in 2 different sessions.
- Max 20 interests. When full, drop the one seen least recently.
- Never save as interests: health or body/medical, upsetting events (death, accidents, scary news), family matters, or other children's names. The prompt tells the AI to return `topic: null` for these, and the app also checks a local blocklist before saving.

**Privacy rules**
- The Worker is a pass-through. It must not store the note, the question or the answer: no KV/D1/R2 writes, no `console.log` of request or response bodies, and Workers Logs/observability must not capture bodies.
- **Never send her name.** Her name lives only in the app. Before sending, the app replaces her name with `{child}` in the question and in the recent history. The AI is told to write `{child}` whenever it would use her name. The app fills in the real name locally just before speaking and displaying. History is stored with `{child}`.
- **Strip personal details before sending** (on device, after speech-to-text, before the request leaves): known names (her name, plus names the parent lists: siblings, friends, teacher, school), phone numbers, street addresses, school names. Replace with neutral words like "a friend", "a school", "a phone number" so the question still makes sense. See the limits below.

**How the AI uses memory**
- At most one callback to memory per answer, and only when it helps the answer (for example, linking "why does it follow us?" to yesterday's moon question).
- Never recite what it knows ("I remember you like dinosaurs, the moon, and…").
- Answers stay 2–3 short sentences at her level. Scary, medical or grown-up topics: gentle, honest, short, and suggest asking Mom or Dad.

**Parent page**
- View, edit and delete every item: each basic, each recent Q&A, each interest (and candidates).
- One "Forget everything" button: clears the whole note **and** the question history. Confirm once before clearing. This also empties the weekly page data.

**Acceptance test**
- Day 1: she asks about the moon.
- Day 2: she asks "why does it follow us?" without saying "moon". The answer must be about the moon following the car, with at most one light callback.
- Also check: a request captured at the Worker contains `{child}`, never her real name, and the Worker logs show no bodies.

### Limits of name/address stripping (tell April; keep in docs)

Stripping is best effort. It catches the predictable cases, not all of them.

- **Speech-to-text sees everything first.** If the app uses the browser's built-in speech recognition (Web Speech API), Chrome and Safari may send her audio to Google or Apple servers *before* any stripping runs. Stripping only protects what goes to the Worker and the AI.
- **Unknown names slip through.** Names the parent listed are caught reliably. A new friend's name she has never mentioned is hard to spot: speech-to-text capitalization is unreliable, and many names are also ordinary words (Rose, Sky, Hope, Jordan, Bean).
- **Misheard words.** If speech-to-text spells a listed name wrong ("Kloey" for "Chloe"), the exact match misses it. Light fuzzy matching helps but will not catch everything.
- **Spoken numbers.** "Five five five, one two three four" arrives as words, not digits. The phone check must handle number words, and still misses unusual phrasing.
- **Vague places.** "Next to the big red church on Maple" is not a clean address pattern. Street number + street word is caught; descriptions of where she lives often are not.
- **Schools.** "X Elementary/School/Preschool/Academy" is caught. A school she calls only by a nickname is not, unless the parent lists it.
- **Indirect details.** Her teacher's description, her street's landmark, her dad's job: none are caught.
- **Wrong hits.** Stripping may sometimes remove a harmless word that looks like a name, making an answer a little vaguer.
- **The AI provider still receives the stripped text.** Anthropic's API does not train on it by default, but it is retained for a limited time under their policy.

Net: listed names, phone numbers, and standard addresses are stripped reliably. Everything else is reduced, not guaranteed.
