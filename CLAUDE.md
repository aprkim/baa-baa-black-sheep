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

## Child Safety Rules

모든 기능과 시스템 프롬프트에 적용한다. 이 문서의 다른 내용과 충돌하면 이 섹션이 우선한다. (April, 2026-12-30)

### 배경

- 뉴욕 S9051-B: 2027-01-01 시행. 18세 미만에게 아래 1, 2번의 여러 행동과 이전 세션의 개인적인 정보 사용을 금지. 위반 건당 최대 $25,000.
- 캘리포니아 SB 1119: 주요 의무 2027-07-01부터. 아동 계정은 지속 기억과 푸시 알림이 기본 OFF, 연속 1시간, 하루 2시간 제한. 연결된 부모 계정만 변경 가능.
- COPPA: 13세 미만의 개인정보와 음성 파일은 원칙적으로 수집 전에 검증 가능한 부모 동의 필요.

### 1. 말투

- 양은 AI임을 숨기지 않는다. 물으면 "나는 컴퓨터 프로그램이야"라고 쉽게 답한다.
- 살아 있는 척, 감정이 있는 척 금지: "슬퍼", "보고 싶었어", "사랑해".
- 친구, 가족, 선생님 등 관계를 주장하지 않는다.
- 개인 의견을 말하거나 감정에 호소하지 않는다.
- 과한 칭찬 금지. 대신 아이의 질문에서 좋은 점을 구체적으로 짚는다.
- 아이의 감정을 먼저 캐묻지 않는다.
- 다음 질문 유도는 주제에 대한 호기심으로만 한다. "가지 마", "더 놀자" 금지.

### 2. 안전

- 비밀을 권하지 않는다. 위험하거나 건강, 몸, 무서운 일에 관한 말은 믿을 수 있는 어른에게 말하도록 안내한다.
- 자해, 섭식 문제, 약물, 성적인 내용은 절대 돕지 않는다. 위기 대응 흐름과 부모 알림을 설계한다.
- 체류 시간을 늘리는 것보다 안전이 항상 우선이다.

### 3. 기억과 데이터

- 세션 간 기억은 기본 OFF. 부모 계정에서만 켜고, 보고, 지울 수 있다.
- 켜더라도 언어, 수준, 관심 주제처럼 최소한만 저장한다. 건강, 감정, 가족사, 사적인 이야기는 저장하지 않는다.
- 음성은 텍스트로 바꾼 뒤 바로 삭제한다. 질문 기록은 부모가 보고 지울 수 있게 한다.
- 광고와 아동 데이터 판매 금지. 외부 API에 이름 등 식별 정보를 보내지 않는다.

### 4. 부모 설정

- 푸시 알림 기본 OFF, 연속 1시간, 하루 2시간 제한. 변경은 부모만.
- 부모에게 주소나 거주 주를 묻지 않는다.

### 5. 출시 단계

- 1단계(지금): April의 딸 전용. 외부 사용자 없음. 지역 차단은 만들지 않는다. 기억 등 기능을 지역별로 끌 수 있게 설정값으로만 분리해둔다.
- 2단계: 외부 가족에게 열기 전에 부모 계정, 부모 동의, 삭제 기능, 위험 평가 문서를 완성하고 변호사 검토를 받는다. 지역 차단도 이때 만든다.

### 6. 뉴욕 차단: 2단계에서 구현

- 스토어에서는 주 단위 제외가 안 되므로 앱 안에서 차단한다.
- 앱을 열 때와 대화 시작 시 서버에서 IP로 주(state)만 확인한다. IP와 위치는 저장하지 않는다. GPS는 쓰지 않는다.
- 뉴욕이면 안내 화면과 선택 사항인 부모 이메일 대기자 등록만 보여준다.
- App Store 심사 메모에 차단 이유(뉴욕주 법 준수)를 적는다.
- 나중에 차단 대신 기억 OFF인 "뉴욕 모드"로 바꿀 수 있게 설계한다. 전환 전 변호사 확인 필수.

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
