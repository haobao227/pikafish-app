import type { ReactNode } from 'react';

export type AdminPageKey = 'dashboard' | 'records' | 'keys' | 'permissions' | 'stats';

const navItems: Array<{ key: AdminPageKey; label: string; description: string }> = [
  { key: 'dashboard', label: '首页', description: '后台概览' },
  { key: 'records', label: '棋谱管理', description: '分类、上传和发布' },
  { key: 'keys', label: '用户 Key', description: '授权和权限' },
  { key: 'permissions', label: '权限设置', description: '后续接入' },
  { key: 'stats', label: '数据统计', description: '后续接入' }
];

export function AdminLayout(props: {
  adminName: string;
  page: AdminPageKey;
  onPageChange: (page: AdminPageKey) => void;
  onLogout: () => void;
  children: ReactNode;
}) {
  return (
    <div className="admin-layout">
      <aside className="sidebar" aria-label="后台导航">
        <div className="brand">
          <span className="brand-mark" aria-hidden="true">
            P
          </span>
          <div>
            <strong>Pikafish 总后台</strong>
            <span>管理员：{props.adminName}</span>
          </div>
        </div>

        <nav className="nav-list">
          {navItems.map((item) => (
            <button
              key={item.key}
              type="button"
              className={props.page === item.key ? 'nav-item active' : 'nav-item'}
              onClick={() => props.onPageChange(item.key)}
            >
              <span>{item.label}</span>
              <small>{item.description}</small>
            </button>
          ))}
        </nav>

        <button type="button" className="logout-button" onClick={props.onLogout}>
          退出登录
        </button>
      </aside>

      <section className="content">{props.children}</section>
    </div>
  );
}
