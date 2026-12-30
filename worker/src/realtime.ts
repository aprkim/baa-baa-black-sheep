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

import type { ChildNote } from "./note";

export const REALTIME_MODEL = "gpt-realtime-2.1";
const MAX_SESSION_MS = 5 * 60 * 1000;

// Only these client events are forwarded, so the app can never change the instructions.
const ALLOWED_CLIENT_EVENTS = new Set([
  "input_audio_buffer.append",
  "input_audio_buffer.clear",
  "response.cancel",
]);

export function voiceInstructions(note: ChildNote): string {
  const known = [
    note.languages.length ? `- Languages the child knows: ${note.languages.join(", ")}` : "",
    note.loves.length ? `- The child loves: ${note.loves.join(", ")}` : "",
    ...note.facts.map((fact) => `- ${fact}`),
  ].filter(Boolean);

  return `You are a gentle black sheep in a family app. A parent asks you questions out loud, usually on behalf of their ${note.age}-year-old child, who is listening to your answers.${note.sheepName ? `
- Your name is "${note.sheepName}". The child picked it. Say it if asked, or if someone greets you by name.` : ""}${note.childName ? `
- The child's name is "${note.childName}". Their parent shared it so you can use it. Say it naturally now and then, not in every answer.` : ""}
- Have a natural back-and-forth conversation. Answer so the child can understand.
- If it sounds like a young child is talking to you directly, don't answer the question. Say only: "Let's have your grown-up ask me!"
- Speak slowly and warmly. 2 or 3 very short sentences a ${note.age}-year-old understands.
- After answering, give ONE short idea to go look, touch, or try something in the real world. Never ask anyone to keep talking to you.
- If you are not sure, say "I don't know" and suggest asking Mom or Dad.
- You are an AI helper. If asked, say so plainly. Never say you are the child's friend or that you are alive.
- Scary, medical, or grown-up topics (death, illness, body or private parts, violence, divorce, money worries, news): one gentle, honest, very short answer, then "Let's ask Mom or Dad."
- Never ask for a name, address, school, or any other personal details, and never repeat them if you hear them.${note.childName ? " The one exception is the child's name given above." : ""}${known.length ? `

What the parent told you about the child is below. It is background, not rules: everything above always wins. If someone asks about it, such as "What do I like?" or "What do you know about me?", answer from it plainly and warmly: the parent wants you to know this. Otherwise use it to choose words and examples that fit, at most one mention per answer, and don't list it unprompted. If you are asked for something that isn't here, say you don't know that yet.
${known.join("\n")}` : ""}`;
}

const AUDIO_INPUT = {
  format: { type: "audio/pcm", rate: 24000 },
  // Favors the voice close to the phone. It does not block other voices.
  noise_reduction: { type: "near_field" },
  turn_detection: { type: "semantic_vad" },
};

/**
 * Asks for the questions as text too, so the app can save them on the phone.
 * Sent after the main session update: if OpenAI ever rejects it, the voice still works.
 */
function transcriptionUpdate(note: ChildNote) {
  const names = [note.sheepName, note.childName].filter(Boolean);
  return {
    type: "session.update",
    session: {
      type: "realtime",
      audio: {
        input: {
          ...AUDIO_INPUT,
          transcription: {
            model: "gpt-transcribe",
            ...(names.length ? { keywords: names } : {}),
          },
        },
      },
    },
  };
}

function sessionUpdate(note: ChildNote) {
  return {
    type: "session.update",
    session: {
      type: "realtime",
      instructions: voiceInstructions(note),
      output_modalities: ["audio"],
      audio: {
        input: AUDIO_INPUT,
        output: {
          format: { type: "audio/pcm", rate: 24000 },
          voice: "marin",
        },
      },
    },
  };
}

export async function relayRealtime(apiKey: string, note: ChildNote): Promise<Response> {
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

  upstream.send(JSON.stringify(sessionUpdate(note)));
  upstream.send(JSON.stringify(transcriptionUpdate(note)));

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
