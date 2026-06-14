import { useMemo, useState } from 'react';

import { AdminApi } from './api/adminApi';
import { AdminLayout, type AdminPageKey } from './components/AdminLayout';
import { clearAdminToken, loadAdminToken } from './auth/adminSession';
import { DashboardPage } from './pages/DashboardPage';
import { LoginPage } from './pages/LoginPage';
import { PlaceholderPage } from './pages/PlaceholderPage';
import { RecordsPage } from './pages/RecordsPage';

export function App() {
  const [token, setToken] = useState(() => loadAdminToken());
  const [adminName, setAdminName] = useState(token ? 'admin' : '');
  const [page, setPage] = useState<AdminPageKey>('dashboard');
  const api = useMemo(() => new AdminApi(() => token), [token]);

  if (!token) {
    return (
      <LoginPage
        onLogin={(name) => {
          setAdminName(name);
          setToken(loadAdminToken());
          setPage('dashboard');
        }}
      />
    );
  }

  function logout() {
    clearAdminToken();
    setToken('');
    setAdminName('');
    setPage('dashboard');
  }

  return (
    <AdminLayout adminName={adminName || 'admin'} page={page} onPageChange={setPage} onLogout={logout}>
      {page === 'dashboard' && <DashboardPage api={api} />}
      {page === 'records' && <RecordsPage api={api} />}
      {page === 'keys' && (
        <PlaceholderPage title="用户 Key" description="这里会用于生成、禁用和查询用户访问 Key。" />
      )}
      {page === 'permissions' && (
        <PlaceholderPage title="权限设置" description="这里会用于维护用户购买状态和棋谱分类权限。" />
      )}
      {page === 'stats' && (
        <PlaceholderPage title="数据统计" description="这里会用于展示下载量、发布量和用户访问数据。" />
      )}
    </AdminLayout>
  );
}
