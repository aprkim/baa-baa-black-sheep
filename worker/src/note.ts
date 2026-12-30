/** The family's note about the child and the sheep. Used for one request, never stored or logged. */
export type ChildNote = {
  sheepName: string;
  /** Empty unless the parent chose to share it with the live voice. */
  childName: string;
  age: number;
  languages: string[];
  loves: string[];
  facts: string[];
  interests: string[];
  recent: { question: string; answer: string }[];
};

export function clip(text: unknown, max: number): string {
  return typeof text === "string" ? text.slice(0, max) : "";
}

const record = (value: unknown): Record<string, unknown> =>
  value && typeof value === "object" ? (value as Record<string, unknown>) : {};
const items = (value: unknown): unknown[] => (Array.isArray(value) ? value : []);
/** One line of plain text, so a note can't look like a new section of the instructions. */
const line = (value: unknown, max: number) => clip(value, max).replace(/[\s<>]+/g, " ").trim();
const lines = (value: unknown, count: number, max: number) =>
  items(value).slice(0, count).map((v) => line(v, max)).filter(Boolean);

/** Accepts anything and returns a note with safe sizes and defaults. */
export function cleanNote(raw: unknown): ChildNote {
  const note = record(raw);
  const basics = record(note.basics);
  const age = typeof basics.age === "number" && Number.isFinite(basics.age) ? Math.round(basics.age) : 4;
  return {
    sheepName: line(note.sheepName, 30),
    childName: line(note.childName, 30),
    age: Math.min(12, Math.max(2, age)),
    languages: lines(basics.languages, 5, 30),
    loves: lines(basics.loves, 10, 40),
    facts: lines(note.facts, 10, 200),
    interests: lines(note.interests, 20, 40),
    recent: items(note.recent).slice(-10).map((r) => ({
      question: clip(record(r).question, 300),
      answer: clip(record(r).answer, 600),
    })),
  };
}

/** The live voice request has no body, so its note arrives as base64 JSON in a header. */
export function noteFromHeader(header: string | null): ChildNote {
  try {
    const bytes = Uint8Array.from(atob(header ?? ""), (c) => c.charCodeAt(0));
    return cleanNote(JSON.parse(new TextDecoder().decode(bytes)));
  } catch {
    return cleanNote(null);
  }
}
