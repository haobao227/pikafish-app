import { z } from 'zod';

export const multiPvSchema = z.union([
  z.literal(1),
  z.literal(2),
  z.literal(3),
  z.literal(4),
  z.literal(5),
  z.literal(6)
]);

export const clientMessageSchema = z.discriminatedUnion('type', [
  z.object({
    type: z.literal('hello'),
    accessKey: z.string().min(1).optional(),
    userKey: z.string().min(1).optional()
  }),
  z.object({
    type: z.literal('start_analysis'),
    fen: z.string().min(1),
    multipv: multiPvSchema
  }),
  z.object({
    type: z.literal('update_position'),
    fen: z.string().min(1)
  }),
  z.object({
    type: z.literal('stop_analysis')
  }),
  z.object({
    type: z.literal('start_ponder'),
    fen: z.string().min(1),
    multipv: multiPvSchema
  }),
  z.object({
    type: z.literal('ponderhit'),
    fen: z.string().min(1)
  }),
  z.object({
    type: z.literal('stop_ponder')
  })
]);

export const analysisArrowSchema = z.object({
  from: z.string().min(2),
  to: z.string().min(2),
  rank: multiPvSchema,
  color: z.string().min(1).optional()
});

export const analysisLineSchema = z.object({
  multipv: multiPvSchema,
  depth: z.number().int().nonnegative(),
  scoreCp: z.number().int().optional(),
  mate: z.number().int().optional(),
  pv: z.array(z.string()),
  pvCn: z.array(z.string()),
  arrows: z.array(analysisArrowSchema),
  raw: z.string()
});

export const analysisErrorCodeSchema = z.enum([
  'AUTH_REQUIRED',
  'INVALID_JSON',
  'INVALID_MESSAGE',
  'SERVER_BUSY',
  'RATE_LIMITED',
  'SESSION_FAILED',
  'ENGINE_EXITED',
  'INTERNAL_ERROR'
]);

export const serverMessageSchema = z.discriminatedUnion('type', [
  z.object({
    type: z.literal('analysis_state'),
    active: z.boolean(),
    fen: z.string().min(1).optional(),
    multipv: multiPvSchema.optional()
  }),
  z.object({
    type: z.literal('analysis_update'),
    fen: z.string().min(1),
    maxDepth: z.number().int().nonnegative(),
    elapsedMs: z.number().int().nonnegative(),
    nodes: z.number().int().nonnegative().optional(),
    nps: z.number().int().nonnegative().optional(),
    lines: z.array(analysisLineSchema),
    debug: z
      .object({
        lineCount: z.number().int().nonnegative()
      })
      .optional()
  }),
  z.object({
    type: z.literal('analysis_error'),
    code: analysisErrorCodeSchema,
    message: z.string().min(1),
    retryable: z.boolean(),
    details: z.record(z.unknown()).optional()
  }),
  z.object({
    type: z.literal('analysis_queued'),
    position: z.number().int().positive(),
    maxQueue: z.number().int().nonnegative()
  })
]);

export type MultiPv = z.infer<typeof multiPvSchema>;
export type AnalysisErrorCode = z.infer<typeof analysisErrorCodeSchema>;
export type ClientMessage = z.infer<typeof clientMessageSchema>;
export type AnalysisArrow = z.infer<typeof analysisArrowSchema>;
export type AnalysisLine = z.infer<typeof analysisLineSchema>;
export type ServerMessage = z.infer<typeof serverMessageSchema>;

export function analysisErrorMessage(
  code: AnalysisErrorCode,
  message: string,
  retryable: boolean,
  details?: Record<string, unknown>
): ServerMessage {
  return details === undefined
    ? { type: 'analysis_error', code, message, retryable }
    : { type: 'analysis_error', code, message, retryable, details };
}
