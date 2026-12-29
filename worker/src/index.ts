import Anthropic from "@anthropic-ai/sdk";
import { DurableObject } from "cloudflare:workers";
import { SYSTEM_PROMPT } from "./prompt";
import { relayRealtime } from "./realtime";

export interface Env {
  ANTHROPIC_API_KEY: string;
  OPENAI_API_KEY: string;
  APP_TOKEN: string;
  REALTIME_ENABLED: string;
  DAILY_LIMIT: string;
  COUNTER: DurableObjectNamespace<DailyCounter>;
}

/** Counts requests per UTC day. Stores only a number, never content. */
export class DailyCounter extends DurableObject {
  async hit(day: string, limit: number): Promise<boolean> {
    const count = ((await this.ctx.storage.get<number>(day)) ?? 0) + 1;
    if (count > limit) return false;
    await this.ctx.storage.put(day, count);
    return true;
  }
}

type RecentItem = { question: string; answer: string };
type ChildNote = {
  basics?: { age?: number; languages?: string[]; loves?: string[] };
  recent?: RecentItem[];
  interests?: string[];
};
type AnswerRequest = { question: string; note?: ChildNote };

const ANSWER_SCHEMA = {
  type: "object",
  properties: {
    answer: { type: "string" },
    followUp: { type: "string" },
    category: { type: "string" },
    topic: { type: ["string", "null"] },
  },
  required: ["answer", "followUp", "category", "topic"],
  additionalProperties: false,
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

/** Constant-time string comparison for the app token. */
function sameToken(a: string, b: string): boolean {
  if (!a || !b || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function clip(text: unknown, max: number): string {
  return typeof text === "string" ? text.slice(0, max) : "";
}

function buildUserMessage(req: AnswerRequest): string {
  const note = req.note ?? {};
  const basics = note.basics ?? {};
  const recent = (note.recent ?? []).slice(-10).map((r) => ({
    question: clip(r.question, 300),
    answer: clip(r.answer, 600),
  }));
  const childNote = {
    age: typeof basics.age === "number" ? basics.age : undefined,
    languages: (basics.languages ?? []).slice(0, 5).map((s) => clip(s, 30)),
    loves: (basics.loves ?? []).slice(0, 10).map((s) => clip(s, 40)),
    interests: (note.interests ?? []).slice(0, 20).map((s) => clip(s, 40)),
    recent,
  };
  return `<child_note>\n${JSON.stringify(childNote)}\n</child_note>\n\n<question>\n${clip(req.question, 500)}\n</question>`;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const isAnswer = request.method === "POST" && url.pathname === "/answer";
    const isRealtime = request.method === "GET" && url.pathname === "/realtime";
    if (!isAnswer && !isRealtime) {
      return json({ error: "not_found" }, 404);
    }
    // Secrets pasted into Cloudflare can carry an invisible space or line break. The app
    // trims what is typed there, so trim here too or the two can never match.
    const appToken = (env.APP_TOKEN ?? "").trim();
    const openAIKey = (env.OPENAI_API_KEY ?? "").trim();
    if (!appToken) {
      // Not the same as a wrong password: the secret isn't reaching this Worker at all.
      console.error("app_token_missing");
      return json({ error: "app_token_missing" }, 403);
    }
    if (!sameToken((request.headers.get("x-app-token") ?? "").trim(), appToken)) {
      return json({ error: "unauthorized" }, 401);
    }
    if (isRealtime) {
      // Parent-speaks mode only until OpenAI approves Zero Data Retention (see CLAUDE.md).
      if (env.REALTIME_ENABLED !== "true" || !openAIKey) {
        return json({ error: "realtime_disabled" }, 403);
      }
      if (request.headers.get("upgrade")?.toLowerCase() !== "websocket") {
        return json({ error: "expected_websocket" }, 426);
      }
    }

    const day = new Date().toISOString().slice(0, 10);
    const counter = env.COUNTER.get(env.COUNTER.idFromName("global"));
    const allowed = await counter.hit(day, Number(env.DAILY_LIMIT) || 150);
    if (!allowed) return json({ error: "daily_limit" }, 429);

    if (isRealtime) return relayRealtime(openAIKey);

    let body: AnswerRequest;
    try {
      body = (await request.json()) as AnswerRequest;
    } catch {
      return json({ error: "bad_json" }, 400);
    }
    if (!body || typeof body.question !== "string" || !body.question.trim()) {
      return json({ error: "missing_question" }, 400);
    }

    const client = new Anthropic({ apiKey: (env.ANTHROPIC_API_KEY ?? "").trim() });
    try {
      const response = await client.beta.messages.create({
        model: "claude-opus-5-5",
        max_tokens: 2000,
        output_config: {
          effort: "low",
          format: { type: "json_schema", schema: ANSWER_SCHEMA },
        },
        betas: ["server-side-fallback-2026-07-01"],
        fallbacks: "default",
        system: SYSTEM_PROMPT,
        messages: [{ role: "user", content: buildUserMessage(body) }],
      });

      if (response.stop_reason === "refusal") {
        return json({
          answer: "That's a big question. Let's ask Mom or Dad.",
          followUp: "Can you go find Mom or Dad and ask them?",
          category: "other",
          topic: null,
        });
      }
      const text = response.content.find((b) => b.type === "text");
      if (!text || text.type !== "text") return json({ error: "no_answer" }, 502);
      return json(JSON.parse(text.text));
    } catch (error) {
      // Log only the error class and status, never the question or the note.
      if (error instanceof Anthropic.APIError) {
        console.error("anthropic_error", error.status);
        return json({ error: "ai_error" }, 502);
      }
      console.error("worker_error");
      return json({ error: "worker_error" }, 500);
    }
  },
};
