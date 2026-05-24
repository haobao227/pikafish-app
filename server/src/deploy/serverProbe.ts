import WebSocket from 'ws';

export interface ProbeOptions {
  baseUrl: string;
  accessKey: string;
  timeoutMs: number;
}

export interface ProbeStep {
  ok: boolean;
  statusCode?: number;
  message: string;
}

export interface WebSocketProbeStep extends ProbeStep {
  authorized: boolean;
}

export interface ProbeReport {
  ok: boolean;
  health: ProbeStep;
  status: ProbeStep;
  websocket: WebSocketProbeStep;
}

export async function probeServer(options: ProbeOptions): Promise<ProbeReport> {
  const health = await probeHealth(options);
  const status = await probeStatus(options);
  const websocket = await probeWebSocket(options);

  return {
    ok: health.ok && status.ok && websocket.ok,
    health,
    status,
    websocket
  };
}

async function probeHealth(options: ProbeOptions): Promise<ProbeStep> {
  return probeHttp(`${trimTrailingSlash(options.baseUrl)}/healthz`, {
    timeoutMs: options.timeoutMs
  });
}

async function probeStatus(options: ProbeOptions): Promise<ProbeStep> {
  return probeHttp(`${trimTrailingSlash(options.baseUrl)}/status`, {
    timeoutMs: options.timeoutMs,
    headers: { 'x-access-key': options.accessKey }
  });
}

async function probeHttp(
  url: string,
  options: { timeoutMs: number; headers?: Record<string, string> }
): Promise<ProbeStep> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), options.timeoutMs);

  try {
    const response = await fetch(url, {
      headers: options.headers,
      signal: controller.signal
    });
    const text = await response.text();
    return {
      ok: response.ok,
      statusCode: response.status,
      message: text
    };
  } catch (error) {
    return {
      ok: false,
      message: formatError(error)
    };
  } finally {
    clearTimeout(timer);
  }
}

async function probeWebSocket(options: ProbeOptions): Promise<WebSocketProbeStep> {
  const url = httpToWsUrl(options.baseUrl);
  const socket = new WebSocket(url);

  try {
    await waitForOpen(socket, options.timeoutMs);
    socket.send(JSON.stringify({ type: 'hello', accessKey: options.accessKey }));
    const message = await readJson(socket, options.timeoutMs);
    const authorized = isIdleAnalysisState(message);

    return {
      ok: authorized,
      authorized,
      message: JSON.stringify(message)
    };
  } catch (error) {
    return {
      ok: false,
      authorized: false,
      message: formatError(error)
    };
  } finally {
    closeSocket(socket);
  }
}

function waitForOpen(socket: WebSocket, timeoutMs: number): Promise<void> {
  if (socket.readyState === WebSocket.OPEN) {
    return Promise.resolve();
  }

  return new Promise<void>((resolve, reject) => {
    const timer = setTimeout(() => {
      cleanup();
      reject(new Error('Timed out waiting for websocket open'));
    }, timeoutMs);
    const cleanup = () => {
      clearTimeout(timer);
      socket.off('open', onOpen);
      socket.off('error', onError);
    };
    const onOpen = () => {
      cleanup();
      resolve();
    };
    const onError = (error: Error) => {
      cleanup();
      reject(error);
    };

    socket.once('open', onOpen);
    socket.once('error', onError);
  });
}

function readJson(socket: WebSocket, timeoutMs: number): Promise<unknown> {
  return new Promise<unknown>((resolve, reject) => {
    const timer = setTimeout(() => {
      cleanup();
      reject(new Error('Timed out waiting for websocket message'));
    }, timeoutMs);
    const cleanup = () => {
      clearTimeout(timer);
      socket.off('message', onMessage);
      socket.off('error', onError);
      socket.off('close', onClose);
    };
    const onMessage = (data: WebSocket.RawData) => {
      cleanup();
      try {
        resolve(JSON.parse(data.toString()));
      } catch (error) {
        reject(error);
      }
    };
    const onError = (error: Error) => {
      cleanup();
      reject(error);
    };
    const onClose = () => {
      cleanup();
      reject(new Error('WebSocket closed before probe response'));
    };

    socket.once('message', onMessage);
    socket.once('error', onError);
    socket.once('close', onClose);
  });
}

function isIdleAnalysisState(message: unknown): boolean {
  return (
    typeof message === 'object' &&
    message !== null &&
    'type' in message &&
    message.type === 'analysis_state' &&
    'active' in message &&
    message.active === false
  );
}

function closeSocket(socket: WebSocket): void {
  if (socket.readyState === WebSocket.OPEN || socket.readyState === WebSocket.CONNECTING) {
    socket.close();
  }
}

function httpToWsUrl(baseUrl: string): string {
  const url = new URL(baseUrl);
  url.protocol = url.protocol === 'https:' ? 'wss:' : 'ws:';
  url.pathname = '/';
  url.search = '';
  return url.toString();
}

function trimTrailingSlash(value: string): string {
  return value.endsWith('/') ? value.slice(0, -1) : value;
}

function formatError(error: unknown): string {
  return error instanceof Error ? error.message : String(error);
}
