import type { Query } from './rental-scope';
import { passages } from './rental-sources';

const model = 'gemini-3.1-flash-lite';
const url =
  'https://generativelanguage.googleapis.com/v1beta/models/' +
  model +
  ':generateContent';
type Result = {
  candidates?: {
    finishReason?: string;
    content?: { parts?: { text?: unknown }[] };
  }[];
};

// Only fixed topic labels and public summaries cross the boundary.
// A reader's question, profile and lease are never part of this function's inputs.
export async function rank(
  key: string,
  match: Query,
): Promise<string | undefined> {
  const index = passages(match.topic).map(({ id, en }) => ({
    id,
    summary: en,
  }));
  const response = await fetch(url, {
    method: 'POST',
    redirect: 'error',
    signal: AbortSignal.timeout(6000),
    headers: { 'content-type': 'application/json', 'x-goog-api-key': key },
    body: JSON.stringify({
      contents: [
        {
          role: 'user',
          parts: [
            {
              text:
                'Rank the best matching passage for this Jordanian rental topic. Return only its id or none if unsupported. ' +
                JSON.stringify({
                  topic: match.topic,
                  focus: match.focus,
                  passages: index,
                }),
            },
          ],
        },
      ],
      generationConfig: {
        temperature: 0,
        responseMimeType: 'application/json',
        responseJsonSchema: {
          type: 'object',
          properties: {
            id: {
              type: 'string',
              enum: [...index.map((item) => item.id), 'none'],
            },
          },
          required: ['id'],
        },
      },
    }),
  });
  if (!response.ok) {
    await response.body?.cancel();
    return;
  }
  const result = (await response.json()) as Result;
  const candidate = result?.candidates?.[0];
  const parts = candidate?.content?.parts;
  if (
    result?.candidates?.length !== 1 ||
    candidate?.finishReason !== 'STOP' ||
    parts?.length !== 1
  )
    return;
  const text = parts[0]?.text;
  if (typeof text !== 'string' || text.length > 96) return;
  const answer = JSON.parse(text) as { id?: unknown } | null;
  if (
    answer &&
    Object.keys(answer).length === 1 &&
    typeof answer.id === 'string'
  )
    return answer.id;
}
