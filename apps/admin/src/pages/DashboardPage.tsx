import { useEffect, useState } from 'react';

import type { AdminApi, AdminOverview } from '../api/adminApi';

export function DashboardPage({ api }: { api: AdminApi }) {
  const [overview, setOverview] = useState<AdminOverview | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  async function loadOverview() {
    setLoading(true);
    setError('');
    try {
      setOverview(await api.overview());
    } catch (err) {
      setError(err instanceof Error ? err.message : '概览加载失败');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void loadOverview();
  }, []);

  return (
    <main className="page-stack">
      <header className="page-header">
        <div>
          <p className="eyebrow">Dashboard</p>
          <h1>后台首页</h1>
        </div>
        <button type="button" className="secondary-button" onClick={() => void loadOverview()}>
          刷新
        </button>
      </header>

      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}

      <section className="metric-grid" aria-live="polite">
        <MetricCard label="线上分类" value={loading ? '--' : String(overview?.categoryCount ?? 0)} />
        <MetricCard label="线上棋谱" value={loading ? '--' : String(overview?.recordCount ?? 0)} />
        <MetricCard label="最近发布" value={loading ? '--' : formatLastImport(overview?.lastImport)} />
      </section>

      <section className="work-panel">
        <h2>当前阶段</h2>
        <p>
          总后台基础入口已接入。下一步会补齐棋谱管理页，用来创建分类、上传 CBF、发布 PFC
          到 App 线上订阅目录。
        </p>
      </section>
    </main>
  );
}

function MetricCard({ label, value }: { label: string; value: string }) {
  return (
    <article className="metric-card">
      <span>{label}</span>
      <strong>{value}</strong>
    </article>
  );
}

function formatLastImport(lastImport: unknown | null | undefined): string {
  if (!lastImport || typeof lastImport !== 'object' || !('time' in lastImport)) {
    return '暂无';
  }

  const value = (lastImport as { time?: unknown }).time;
  return typeof value === 'string' ? value.replace('T', ' ').slice(0, 19) : '暂无';
}
