// Shared structured JSON logger for scaffolded Workers.
// ADAPT: none — copy to src/logger.ts; call `createLogger('<service>')` once
// per module group, and `requestLogger(logger, request)` once per request.
// Emits one JSON line per call: { level, msg, ts, service, ...fields }.
// Never pass secrets, tokens, query strings, or raw PII as fields. Log ids as
// `idForLog(id)`; field names are `user_id` and `error`.

export type LogFields = Record<string, unknown>;
export type LogMethod = (msg: string, fields?: LogFields) => void;

export interface Logger {
  debug: LogMethod;
  info: LogMethod;
  warn: LogMethod;
  error: LogMethod;
  child: (fields: LogFields) => Logger;
}

type Level = 'debug' | 'info' | 'warn' | 'error';

const SINKS: Record<Level, (line: string) => void> = {
  debug: (l) => console.debug(l),
  info: (l) => console.log(l),
  warn: (l) => console.warn(l),
  error: (l) => console.error(l),
};

// W3C Trace Context: version-traceid(32 hex)-parentid(16 hex)-flags
const TRACEPARENT_RE = /^[0-9a-f]{2}-([0-9a-f]{32})-[0-9a-f]{16}-[0-9a-f]{2}$/;
const ZERO_TRACE_ID = '0'.repeat(32);

export function createLogger(service: string, base: LogFields = {}): Logger {
  const emit = (level: Level, msg: string, fields: LogFields = {}): void => {
    SINKS[level](
      JSON.stringify({ ...base, ...fields, level, msg, ts: new Date().toISOString(), service })
    );
  };
  return {
    debug: (msg, fields) => emit('debug', msg, fields),
    info: (msg, fields) => emit('info', msg, fields),
    warn: (msg, fields) => emit('warn', msg, fields),
    error: (msg, fields) => emit('error', msg, fields),
    child: (fields) => createLogger(service, { ...base, ...fields }),
  };
}

const LOG_ID_LENGTH = 8;

/**
 * The sanctioned way to log an identifier (user, coupon row, target): the
 * first 8 characters. Pass row ids only; a bearer credential such as a coupon
 * code is never logged in any form, so never pass one here.
 */
export function idForLog(id: string): string {
  return id.slice(0, LOG_ID_LENGTH);
}

function traceIdFor(request: Request): string {
  const match = TRACEPARENT_RE.exec(request.headers.get('traceparent') ?? '');
  if (match && match[1] !== ZERO_TRACE_ID) return match[1]!;
  return request.headers.get('cf-ray') ?? crypto.randomUUID();
}

/** Per-request child logger: adds trace_id, method, and path (no query string). */
export function requestLogger(base: Logger, request: Request): Logger {
  return base.child({
    trace_id: traceIdFor(request),
    method: request.method,
    path: new URL(request.url).pathname,
  });
}
