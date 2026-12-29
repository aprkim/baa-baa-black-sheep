/**
 * OpenAI Realtime voice relay. OFF unless REALTIME_ENABLED = "true".
 * Parent-speaks mode: a grown-up asks, the child listens. The child must not talk
 * to it until OpenAI approves Zero Data Retention for the org (OpenAI's under-18
 * guidance requires ZDR for personal data of children under 13).
 *
 * The app opens a WebSocket here; the Worker opens one to OpenAI with the
 * secret key, sets the kid-safe session itself, and relays audio both ways.
 * Nothing is stored or logged.
 */

export const REALTIME_MODEL = "gpt-realtime-2.1";
const MAX_SESSION_MS = 5 * 60 * 1000;

// Only these client events are forwarded, so the app can never change the instructions.
const ALLOWED_CLIENT_EVENTS = new Set([
  "input_audio_buffer.append",
  "input_audio_buffer.clear",
  "response.cancel",
]);

export const VOICE_INSTRUCTIONS = `You are a gentle black sheep in a family app. A parent asks you questions out loud, usually on behalf of their 4-year-old child, who is listening to your answers.
- Have a natural back-and-forth conversation. Answer so the child can understand.
- If it sounds like a young child is talking to you directly, don't answer the question. Say only: "Let's have your grown-up ask me!"
- Speak slowly and warmly. 2 or 3 very short sentences a 4-year-old understands.
- After answering, give ONE short idea to go look, touch, or try something in the real world. Never ask anyone to keep talking to you.
- If you are not sure, say "I don't know" and suggest asking Mom or Dad.
- You are an AI helper. If asked, say so plainly. Never say you are the child's friend or that you are alive.
- Scary, medical, or grown-up topics (death, illness, body or private parts, violence, divorce, money worries, news): one gentle, honest, very short answer, then "Let's ask Mom or Dad."
- Never ask for a name, address, school, or any other personal details, and never repeat them if you hear them.`;

function sessionUpdate() {
  return {
    type: "session.update",
    session: {
      type: "realtime",
      instructions: VOICE_INSTRUCTIONS,
      output_modalities: ["audio"],
      audio: {
        input: {
          format: { type: "audio/pcm", rate: 24000 },
          // Favors the voice close to the phone. It does not block other voices.
          noise_reduction: { type: "near_field" },
          turn_detection: { type: "semantic_vad" },
        },
        output: {
          format: { type: "audio/pcm", rate: 24000 },
          voice: "marin",
        },
      },
    },
  };
}

export async function relayRealtime(apiKey: string): Promise<Response> {
  const upstreamResponse = await fetch(
    `https://api.openai.com/v1/realtime?model=${REALTIME_MODEL}`,
    { headers: { Upgrade: "websocket", Authorization: `Bearer ${apiKey}` } },
  );
  const upstream = upstreamResponse.webSocket;
  if (!upstream) {
    console.error("realtime_upstream_failed", upstreamResponse.status);
    return new Response(null, { status: 502 });
  }
  upstream.accept();

  const pair = new WebSocketPair();
  const [client, server] = Object.values(pair);
  server.accept();

  upstream.send(JSON.stringify(sessionUpdate()));

  const closeBoth = () => {
    try { server.close(1000, "done"); } catch {}
    try { upstream.close(1000, "done"); } catch {}
  };
  const timer = setTimeout(closeBoth, MAX_SESSION_MS);

  server.addEventListener("message", (event) => {
    if (typeof event.data !== "string") return;
    let type: unknown;
    try {
      type = (JSON.parse(event.data) as { type?: unknown }).type;
    } catch {
      return;
    }
    if (typeof type === "string" && ALLOWED_CLIENT_EVENTS.has(type)) upstream.send(event.data);
  });
  upstream.addEventListener("message", (event) => {
    try { server.send(event.data); } catch {}
  });
  server.addEventListener("close", () => { clearTimeout(timer); closeBoth(); });
  upstream.addEventListener("close", () => { clearTimeout(timer); closeBoth(); });
  server.addEventListener("error", () => closeBoth());
  upstream.addEventListener("error", () => closeBoth());

  return new Response(null, { status: 101, webSocket: client });
}
