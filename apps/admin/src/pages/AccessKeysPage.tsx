import { FormEvent, useEffect, useMemo, useState } from 'react';

import type {
  AccessKeyRecord,
  AdminApi,
  EntitlementDefinition
} from '../api/adminApi';

interface KeyFormState {
  label: string;
  expiresAt: string;
  note: string;
  entitlements: string[];
}

const initialForm: KeyFormState = {
  label: '',
  expiresAt: '',
  note: '',
  entitlements: ['online_engine', 'records_free', 'local_engine']
};

export function AccessKeysPage({ api }: { api: AdminApi }) {
  const [keys, setKeys] = useState<AccessKeyRecord[]>([]);
  const [entitlements, setEntitlements] = useState<EntitlementDefinition[]>([]);
  const [form, setForm] = useState<KeyFormState>(initialForm);
  const [generatedSecret, setGeneratedSecret] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const entitlementMap = useMemo(
    () => new Map(entitlements.map((item) => [item.key, item])),
    [entitlements]
  );

  async function loadKeys() {
    setLoading(true);
    setError('');
    try {
      const result = await api.listAccessKeys();
      setKeys(result.keys);
      setEntitlements(result.entitlements);
    } catch (err) {
      setError(err instanceof Error ? err.message : '用户 Key 加载失败');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void loadKeys();
  }, []);

  async function submitKey(event: FormEvent) {
    event.preventDefault();
    const label = form.label.trim();
    if (!label) {
      setError('请填写用户 Key 名称');
      return;
    }

    setSaving(true);
    setError('');
    setMessage('');
    setGeneratedSecret('');
    try {
      const result = await api.createAccessKey({
        label,
        entitlements: form.entitlements,
        expiresAt: form.expiresAt.trim() || null,
        note: form.note
      });
      setGeneratedSecret(result.secret);
      setMessage('用户 Key 已创建，请立刻复制保存明文 Key。刷新后后台不会再次显示。');
      setForm(initialForm);
      await loadKeys();
    } catch (err) {
      setError(err instanceof Error ? err.message : '用户 Key 创建失败');
    } finally {
      setSaving(false);
    }
  }

  async function mutateKey(errorMessage: string, action: () => Promise<void>) {
    setError('');
    setMessage('');
    try {
      await action();
      setMessage('修改已保存');
      await loadKeys();
    } catch (err) {
      setError(err instanceof Error ? err.message : errorMessage);
    }
  }

  async function renameKey(key: AccessKeyRecord) {
    const label = window.prompt('请输入新的用户 Key 名称', key.label)?.trim();
    if (!label || label === key.label) {
      return;
    }
    await mutateKey('用户 Key 重命名失败', () => api.updateAccessKey(key.id, { label }).then());
  }

  async function toggleKeyStatus(key: AccessKeyRecord) {
    await mutateKey('用户 Key 状态修改失败', () =>
      api
        .updateAccessKey(key.id, {
          status: key.status === 'active' ? 'disabled' : 'active'
        })
        .then()
    );
  }

  async function editKeyEntitlements(key: AccessKeyRecord) {
    const input = window.prompt('请输入权限 Key，多个权限用英文逗号分隔', key.entitlements.join(','));
    if (input === null) {
      return;
    }
    await mutateKey('用户 Key 权限修改失败', () =>
      api
        .updateAccessKey(key.id, {
          entitlements: input
            .split(',')
            .map((item) => item.trim())
            .filter(Boolean)
        })
        .then()
    );
  }

  async function editKeyExpiresAt(key: AccessKeyRecord) {
    const input = window.prompt('请输入过期时间 ISO 字符串，留空表示永不过期', key.expiresAt ?? '');
    if (input === null) {
      return;
    }
    await mutateKey('用户 Key 过期时间修改失败', () =>
      api.updateAccessKey(key.id, { expiresAt: input.trim() || null }).then()
    );
  }

  async function removeKey(key: AccessKeyRecord) {
    if (!window.confirm(`确定删除用户 Key「${key.label}」吗？删除后无法恢复。`)) {
      return;
    }
    await mutateKey('用户 Key 删除失败', () => api.deleteAccessKey(key.id));
  }

  function toggleEntitlement(key: string) {
    setForm((current) => {
      const exists = current.entitlements.includes(key);
      return {
        ...current,
        entitlements: exists
          ? current.entitlements.filter((item) => item !== key)
          : [...current.entitlements, key]
      };
    });
  }

  return (
    <main className="page-stack">
      <header className="page-header">
        <div>
          <p className="eyebrow">Keys</p>
          <h1>用户 Key</h1>
        </div>
        <button type="button" className="secondary-button" onClick={() => void loadKeys()}>
          刷新
        </button>
      </header>

      {(message || error || generatedSecret) && (
        <div className="status-stack" aria-live="polite">
          {message && <p className="form-success">{message}</p>}
          {generatedSecret && (
            <div className="secret-panel">
              <strong>新 Key 明文</strong>
              <code>{generatedSecret}</code>
              <button
                type="button"
                className="secondary-button"
                onClick={() => void navigator.clipboard.writeText(generatedSecret)}
              >
                复制 Key
              </button>
            </div>
          )}
          {error && (
            <p className="form-error" role="alert">
              {error}
            </p>
          )}
        </div>
      )}

      <section className="keys-grid">
        <form className="work-panel key-form" onSubmit={submitKey}>
          <h2>新建用户 Key</h2>
          <label className="field" htmlFor="key-label">
            Key 名称
            <input
              id="key-label"
              value={form.label}
              onChange={(event) => setForm((current) => ({ ...current, label: event.target.value }))}
              placeholder="例如 测试用户 / 会员A"
            />
          </label>
          <label className="field" htmlFor="key-expires-at">
            过期时间
            <input
              id="key-expires-at"
              value={form.expiresAt}
              onChange={(event) =>
                setForm((current) => ({ ...current, expiresAt: event.target.value }))
              }
              placeholder="留空表示永不过期，例如 2026-12-31T23:59:59.000Z"
            />
          </label>
          <label className="field" htmlFor="key-note">
            备注
            <textarea
              id="key-note"
              value={form.note}
              onChange={(event) => setForm((current) => ({ ...current, note: event.target.value }))}
              rows={3}
              placeholder="可填写用户来源、购买套餐或测试说明"
            />
          </label>

          <fieldset className="entitlement-fieldset">
            <legend>权限</legend>
            {entitlements.map((entitlement) => (
              <label key={entitlement.key} className="checkbox-row">
                <input
                  type="checkbox"
                  checked={form.entitlements.includes(entitlement.key)}
                  onChange={() => toggleEntitlement(entitlement.key)}
                />
                <span>
                  <strong>{entitlement.title}</strong>
                  <small>{entitlement.description}</small>
                </span>
              </label>
            ))}
          </fieldset>

          <button type="submit" className="primary-button" disabled={saving}>
            {saving ? '创建中' : '创建 Key'}
          </button>
        </form>

        <section className="work-panel key-list-panel">
          <div className="section-heading">
            <h2>Key 列表</h2>
            <span>{loading ? '加载中' : `${keys.length} 个 Key`}</span>
          </div>

          <div className="table-wrap">
            <table className="data-table key-table">
              <thead>
                <tr>
                  <th>名称</th>
                  <th>状态</th>
                  <th>权限</th>
                  <th>过期时间</th>
                  <th>最后使用</th>
                  <th>操作</th>
                </tr>
              </thead>
              <tbody>
                {loading && (
                  <tr>
                    <td colSpan={6}>用户 Key 加载中</td>
                  </tr>
                )}
                {!loading && keys.length === 0 && (
                  <tr>
                    <td colSpan={6}>暂无用户 Key，请先新建一个。</td>
                  </tr>
                )}
                {!loading &&
                  keys.map((key) => (
                    <tr key={key.id}>
                      <td>
                        <strong>{key.label}</strong>
                        {key.note && <small className="table-note">{key.note}</small>}
                      </td>
                      <td>
                        <span className={key.status === 'active' ? 'status-badge published' : 'status-badge'}>
                          {key.status === 'active' ? '启用' : '停用'}
                        </span>
                      </td>
                      <td>{formatEntitlements(key.entitlements, entitlementMap)}</td>
                      <td>{key.expiresAt ?? '永不过期'}</td>
                      <td>{key.lastUsedAt ?? '暂无'}</td>
                      <td>
                        <div className="row-actions">
                          <button type="button" onClick={() => void renameKey(key)}>
                            重命名
                          </button>
                          <button type="button" onClick={() => void toggleKeyStatus(key)}>
                            {key.status === 'active' ? '停用' : '启用'}
                          </button>
                          <button type="button" onClick={() => void editKeyEntitlements(key)}>
                            权限
                          </button>
                          <button type="button" onClick={() => void editKeyExpiresAt(key)}>
                            过期
                          </button>
                          <button type="button" onClick={() => void removeKey(key)}>
                            删除
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
              </tbody>
            </table>
          </div>
        </section>
      </section>
    </main>
  );
}

function formatEntitlements(
  keys: string[],
  entitlementMap: Map<string, EntitlementDefinition>
): string {
  if (keys.length === 0) {
    return '无权限';
  }

  return keys.map((key) => entitlementMap.get(key)?.title ?? key).join('、');
}
