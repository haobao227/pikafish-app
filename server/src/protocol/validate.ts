import { ZodError } from 'zod';

import { clientMessageSchema, type ClientMessage } from './messages.js';

export function parseClientMessage(value: unknown): ClientMessage {
  try {
    return clientMessageSchema.parse(value);
  } catch (error) {
    if (error instanceof ZodError) {
      throw new Error(`Invalid client message: ${error.issues.map(formatIssue).join('; ')}`);
    }

    throw error;
  }
}

function formatIssue(issue: ZodError['issues'][number]): string {
  const path = issue.path.length > 0 ? issue.path.join('.') : '<root>';
  return `${path}: ${issue.message}`;
}
