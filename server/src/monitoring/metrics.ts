import type { EnginePoolSnapshot } from '../engine/enginePool.js';
import type { RuntimeSnapshot } from '../runtime/serverRuntimeState.js';

export interface MonitoringSnapshot extends RuntimeSnapshot {
  engine?: EnginePoolSnapshot;
}

export function renderPrometheusMetrics(snapshot: MonitoringSnapshot): string {
  const lines = [
    '# HELP pikafish_uptime_ms Server uptime in milliseconds.',
    '# TYPE pikafish_uptime_ms gauge',
    metric('pikafish_uptime_ms', snapshot.uptimeMs),
    '# HELP pikafish_connections_active Active websocket connections.',
    '# TYPE pikafish_connections_active gauge',
    metric('pikafish_connections_active', snapshot.connections.active),
    '# HELP pikafish_connections_authorized Authorized websocket connections.',
    '# TYPE pikafish_connections_authorized gauge',
    metric('pikafish_connections_authorized', snapshot.connections.authorized),
    '# HELP pikafish_connections_accepted_total Total accepted websocket connections.',
    '# TYPE pikafish_connections_accepted_total counter',
    metric('pikafish_connections_accepted_total', snapshot.connections.totalAccepted),
    '# HELP pikafish_connections_rejected_capacity_total Capacity rejected websocket connections.',
    '# TYPE pikafish_connections_rejected_capacity_total counter',
    metric('pikafish_connections_rejected_capacity_total', snapshot.connections.rejectedCapacity),
    '# HELP pikafish_connections_rejected_unauthorized_total Unauthorized websocket rejections.',
    '# TYPE pikafish_connections_rejected_unauthorized_total counter',
    metric(
      'pikafish_connections_rejected_unauthorized_total',
      snapshot.connections.rejectedUnauthorized
    ),
    '# HELP pikafish_connections_rate_limited_total Rate limited websocket messages.',
    '# TYPE pikafish_connections_rate_limited_total counter',
    metric('pikafish_connections_rate_limited_total', snapshot.connections.rateLimited),
    '# HELP pikafish_sessions_total Runtime session snapshots currently retained.',
    '# TYPE pikafish_sessions_total gauge',
    metric('pikafish_sessions_total', snapshot.sessions.length)
  ];

  if (snapshot.engine !== undefined) {
    lines.push(
      '# HELP pikafish_engine_active Active Pikafish engine processes.',
      '# TYPE pikafish_engine_active gauge',
      metric('pikafish_engine_active', snapshot.engine.active),
      '# HELP pikafish_engine_max Maximum concurrent Pikafish engine processes.',
      '# TYPE pikafish_engine_max gauge',
      metric('pikafish_engine_max', snapshot.engine.max),
      '# HELP pikafish_engine_queued Queued analysis requests waiting for an engine.',
      '# TYPE pikafish_engine_queued gauge',
      metric('pikafish_engine_queued', snapshot.engine.queued),
      '# HELP pikafish_engine_rejected_total Engine lease requests rejected or timed out.',
      '# TYPE pikafish_engine_rejected_total counter',
      metric('pikafish_engine_rejected_total', snapshot.engine.rejected)
    );
  }

  return `${lines.join('\n')}\n`;
}

function metric(name: string, value: number): string {
  return `${name} ${Number.isFinite(value) ? value : 0}`;
}
