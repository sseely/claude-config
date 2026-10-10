import { describe, expect, it } from 'vitest';
import type Anthropic from '@anthropic-ai/sdk';
import { requestTranslation } from './translate';

const TARGET = { ns: 'common', lang: 'es' };

function stubClient(reply: { stop_reason: string; text: string }): Anthropic {
  return {
    messages: {
      create: async () => ({
        stop_reason: reply.stop_reason,
        content: [{ type: 'text', text: reply.text }],
      }),
    },
  } as unknown as Anthropic;
}

describe('requestTranslation', () => {
  it('parses the JSON object from a text block', async () => {
    const client = stubClient({ stop_reason: 'end_turn', text: '{"a":"hola"}' });
    expect(await requestTranslation(client, 'p', TARGET)).toEqual({ a: 'hola' });
  });

  it('throws naming lang/namespace on max_tokens truncation', async () => {
    const client = stubClient({ stop_reason: 'max_tokens', text: '{"a":"ho' });
    await expect(requestTranslation(client, 'p', TARGET)).rejects.toThrow(/es\/common.*truncated/);
  });

  it('throws naming lang/namespace when no JSON is present', async () => {
    const client = stubClient({ stop_reason: 'end_turn', text: 'sorry' });
    await expect(requestTranslation(client, 'p', TARGET)).rejects.toThrow(/No JSON.*es\/common/);
  });
});
