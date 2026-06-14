import { FormEvent, useEffect, useRef, useState } from 'react';

import { AdminApi, AdminApiError } from '../api/adminApi';
import { saveAdminToken } from '../auth/adminSession';

export function LoginPage({ onLogin }: { onLogin: (adminName: string) => void }) {
  const [token, setToken] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    inputRef.current?.focus();
  }, []);

  async function submit(event: FormEvent) {
    event.preventDefault();
    const nextToken = token.trim();
    if (!nextToken) {
      return;
    }

    setLoading(true);
    setError('');

    try {
      const admin = await new AdminApi(() => nextToken).me();
      saveAdminToken(nextToken);
      onLogin(admin.name);
    } catch (err) {
      setError(err instanceof AdminApiError ? err.message : '登录失败');
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="login-page">
      <form className="login-panel" onSubmit={submit}>
        <p className="eyebrow">Pikafish Admin</p>
        <h1>登录总后台</h1>
        <p className="login-copy">请输入服务端配置的 ADMIN_TOKEN。这个入口只给后台管理员使用。</p>

        <label className="field" htmlFor="admin-token">
          管理员 Token
          <input
            id="admin-token"
            ref={inputRef}
            value={token}
            onChange={(event) => setToken(event.target.value)}
            placeholder="例如 secret-admin"
            autoComplete="off"
          />
        </label>

        {error && (
          <p className="form-error" role="alert">
            {error}
          </p>
        )}

        <button type="submit" className="primary-button" disabled={loading || token.trim() === ''}>
          {loading ? '登录中' : '登录'}
        </button>
      </form>
    </main>
  );
}
