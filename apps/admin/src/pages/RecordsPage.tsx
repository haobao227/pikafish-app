import { ChangeEvent, FormEvent, useEffect, useMemo, useState } from 'react';

import type {
  AdminApi,
  AdminCategory,
  AdminSourceRecord,
  PublishResult
} from '../api/adminApi';

interface CategoryFormState {
  title: string;
  sourceDir: string;
  sortOrder: string;
}

const initialForm: CategoryFormState = {
  title: '',
  sourceDir: '',
  sortOrder: '10'
};

const savedDraftMessage = '修改已保存，点击发布线上棋谱后 App 才能看到变化。';

export function RecordsPage({ api }: { api: AdminApi }) {
  const [categories, setCategories] = useState<AdminCategory[]>([]);
  const [selectedCategoryId, setSelectedCategoryId] = useState('');
  const [sources, setSources] = useState<AdminSourceRecord[]>([]);
  const [form, setForm] = useState<CategoryFormState>(initialForm);
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const [loadingCategories, setLoadingCategories] = useState(true);
  const [loadingSources, setLoadingSources] = useState(false);
  const [creating, setCreating] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [publishing, setPublishing] = useState(false);
  const [publishResult, setPublishResult] = useState<PublishResult | null>(null);

  const selectedCategory = useMemo(
    () => categories.find((category) => category.id === selectedCategoryId) ?? null,
    [categories, selectedCategoryId]
  );

  async function loadCategories(nextSelectedId = selectedCategoryId) {
    setLoadingCategories(true);
    setError('');
    try {
      const nextCategories = await api.listCategories();
      setCategories(nextCategories);
      if (nextCategories.length === 0) {
        setSelectedCategoryId('');
      } else if (nextSelectedId && nextCategories.some((category) => category.id === nextSelectedId)) {
        setSelectedCategoryId(nextSelectedId);
      } else {
        setSelectedCategoryId(nextCategories[0].id);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类加载失败');
    } finally {
      setLoadingCategories(false);
    }
  }

  async function loadSources(categoryId: string) {
    if (!categoryId) {
      setSources([]);
      return;
    }

    setLoadingSources(true);
    setError('');
    try {
      setSources(await api.listSources(categoryId));
    } catch (err) {
      setError(err instanceof Error ? err.message : '源文件加载失败');
    } finally {
      setLoadingSources(false);
    }
  }

  useEffect(() => {
    void loadCategories();
  }, []);

  useEffect(() => {
    void loadSources(selectedCategoryId);
  }, [selectedCategoryId]);

  async function submitCategory(event: FormEvent) {
    event.preventDefault();
    const title = form.title.trim();
    const sourceDir = (form.sourceDir.trim() || title).trim();
    const sortOrder = Number.parseInt(form.sortOrder, 10);

    if (!title || !sourceDir || Number.isNaN(sortOrder)) {
      setError('请填写分类名称、分类目录和排序值');
      return;
    }

    setCreating(true);
    setError('');
    setMessage('');
    try {
      const category = await api.createCategory({
        title,
        sourceDir,
        sortOrder,
        accessTier: 'free',
        entitlementKey: null,
        locked: false
      });
      setForm({ ...initialForm, sortOrder: String(sortOrder + 10) });
      setMessage('分类已创建，可以上传 CBF 源棋谱');
      await loadCategories(category.id);
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类创建失败');
    } finally {
      setCreating(false);
    }
  }

  function updateForm(field: keyof CategoryFormState, value: string) {
    setForm((current) => {
      if (field === 'title' && current.sourceDir.trim() === slugSourceDir(current.title)) {
        return { ...current, title: value, sourceDir: slugSourceDir(value) };
      }
      return { ...current, [field]: value };
    });
  }

  function selectFile(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0] ?? null;
    if (file !== null && !file.name.toLowerCase().endsWith('.cbf')) {
      setSelectedFile(null);
      setError('只允许上传 .cbf 棋谱文件');
      return;
    }
    setSelectedFile(file);
    setError('');
  }

  async function uploadSource() {
    if (!selectedCategoryId || selectedFile === null) {
      return;
    }

    setUploading(true);
    setError('');
    setMessage('');
    try {
      await api.uploadCbf(selectedCategoryId, selectedFile);
      setSelectedFile(null);
      setMessage('源文件已保存，点击发布后 App 才能看到');
      await loadSources(selectedCategoryId);
    } catch (err) {
      setError(err instanceof Error ? err.message : '上传失败');
    } finally {
      setUploading(false);
    }
  }

  async function publishRecords() {
    setPublishing(true);
    setError('');
    setMessage('');
    setPublishResult(null);
    try {
      const result = await api.publishRecords();
      setPublishResult(result);
      setMessage(
        result.failureCount === 0
          ? '发布成功，App 线上订阅可以拉取最新棋谱'
          : '发布完成，但存在失败文件，请检查失败列表'
      );
    } catch (err) {
      setError(err instanceof Error ? err.message : '发布失败');
    } finally {
      setPublishing(false);
    }
  }

  async function refreshRecords(nextSelectedId = selectedCategoryId) {
    await loadCategories(nextSelectedId);
    if (nextSelectedId) {
      await loadSources(nextSelectedId);
    }
  }

  async function renameCategory(category: AdminCategory) {
    const title = window.prompt('请输入新的分类名称', category.title)?.trim();
    if (!title || title === category.title) {
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.updateCategory(category.id, { title });
      await refreshRecords(category.id);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类修改失败');
    }
  }

  async function toggleCategoryPublished(category: AdminCategory) {
    setError('');
    setMessage('');
    try {
      await api.updateCategory(category.id, { published: !category.published });
      await refreshRecords(category.id);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类修改失败');
    }
  }

  async function reorderCategory(category: AdminCategory) {
    const input = window.prompt('请输入新的分类排序值', String(category.sortOrder));
    if (input === null) {
      return;
    }

    const sortOrder = Number.parseInt(input, 10);
    if (Number.isNaN(sortOrder)) {
      setError('排序值必须是整数');
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.updateCategory(category.id, { sortOrder });
      await refreshRecords(category.id);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类修改失败');
    }
  }

  async function removeCategory(category: AdminCategory) {
    if (!window.confirm(`确定删除分类“${category.title}”？`)) {
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.deleteCategory(category.id);
      await loadCategories('');
      setSources([]);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '分类删除失败');
    }
  }

  async function renameSource(source: AdminSourceRecord) {
    if (!selectedCategoryId) {
      return;
    }

    const title = window.prompt('请输入新的棋谱标题', source.title)?.trim();
    if (!title || title === source.title) {
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.updateSource(selectedCategoryId, source.fileName, { title });
      await refreshRecords(selectedCategoryId);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '源棋谱修改失败');
    }
  }

  async function toggleSourcePublished(source: AdminSourceRecord) {
    if (!selectedCategoryId) {
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.updateSource(selectedCategoryId, source.fileName, {
        published: !source.published
      });
      await refreshRecords(selectedCategoryId);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '源棋谱修改失败');
    }
  }

  async function reorderSource(source: AdminSourceRecord) {
    if (!selectedCategoryId) {
      return;
    }

    const input = window.prompt('请输入新的棋谱排序值', String(source.sortOrder));
    if (input === null) {
      return;
    }

    const sortOrder = Number.parseInt(input, 10);
    if (Number.isNaN(sortOrder)) {
      setError('排序值必须是整数');
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.updateSource(selectedCategoryId, source.fileName, { sortOrder });
      await refreshRecords(selectedCategoryId);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '源棋谱修改失败');
    }
  }

  async function removeSource(source: AdminSourceRecord) {
    if (!selectedCategoryId || !window.confirm(`确定删除源棋谱“${source.fileName}”？`)) {
      return;
    }

    setError('');
    setMessage('');
    try {
      await api.deleteSource(selectedCategoryId, source.fileName);
      await refreshRecords(selectedCategoryId);
      setMessage(savedDraftMessage);
    } catch (err) {
      setError(err instanceof Error ? err.message : '源棋谱删除失败');
    }
  }

  return (
    <main className="page-stack">
      <header className="page-header">
        <div>
          <p className="eyebrow">Records</p>
          <h1>棋谱管理</h1>
        </div>
        <button type="button" className="secondary-button" onClick={() => void loadCategories()}>
          刷新
        </button>
      </header>

      {(message || error) && (
        <div className="status-stack" aria-live="polite">
          {message && <p className="form-success">{message}</p>}
          {error && (
            <p className="form-error" role="alert">
              {error}
            </p>
          )}
        </div>
      )}

      <section className="records-grid">
        <aside className="work-panel category-panel">
          <div className="section-heading">
            <h2>分类</h2>
            <span>{loadingCategories ? '加载中' : `${categories.length} 个分类`}</span>
          </div>

          <div className="category-list" role="list">
            {categories.length === 0 && (
              <p className="empty-text">暂无分类，请先创建一个一级分类。</p>
            )}
            {categories.map((category) => (
              <div
                key={category.id}
                className={
                  category.id === selectedCategoryId ? 'category-item active' : 'category-item'
                }
                role="listitem"
              >
                <button
                  type="button"
                  className="category-main"
                  onClick={() => setSelectedCategoryId(category.id)}
                >
                  <strong>{category.title}</strong>
                  <span>{category.sourceDir}</span>
                  <span className="meta-line">
                    <span className={category.published ? 'status-badge published' : 'status-badge'}>
                      {category.published ? '已上架' : '已下架'}
                    </span>
                    <span>排序 {category.sortOrder}</span>
                  </span>
                </button>
                <div className="row-actions" aria-label={`${category.title} 操作`}>
                  <button type="button" onClick={() => void renameCategory(category)}>
                    重命名
                  </button>
                  <button type="button" onClick={() => void toggleCategoryPublished(category)}>
                    {category.published ? '下架' : '上架'}
                  </button>
                  <button type="button" onClick={() => void reorderCategory(category)}>
                    排序
                  </button>
                  <button type="button" onClick={() => void removeCategory(category)}>
                    删除
                  </button>
                </div>
              </div>
            ))}
          </div>

          <form className="inline-form" onSubmit={submitCategory}>
            <h3>新建分类</h3>
            <label className="field" htmlFor="category-title">
              分类名称
              <input
                id="category-title"
                value={form.title}
                onChange={(event) => updateForm('title', event.target.value)}
                placeholder="例如 中局-五六炮攻杀技巧"
              />
            </label>
            <label className="field" htmlFor="category-source-dir">
              源目录
              <input
                id="category-source-dir"
                value={form.sourceDir}
                onChange={(event) => updateForm('sourceDir', event.target.value)}
                placeholder="默认使用分类名称"
              />
            </label>
            <label className="field" htmlFor="category-sort-order">
              排序值
              <input
                id="category-sort-order"
                type="number"
                value={form.sortOrder}
                onChange={(event) => updateForm('sortOrder', event.target.value)}
              />
            </label>
            <button type="submit" className="primary-button" disabled={creating}>
              {creating ? '创建中' : '创建分类'}
            </button>
          </form>
        </aside>

        <section className="work-panel source-panel">
          <div className="section-heading">
            <div>
              <h2>{selectedCategory?.title ?? '请选择分类'}</h2>
              {selectedCategory && <p>{selectedCategory.sourceDir}</p>}
            </div>
            <button
              type="button"
              className="secondary-button"
              disabled={!selectedCategoryId || publishing}
              onClick={() => void publishRecords()}
            >
              {publishing ? '发布中' : '发布线上棋谱'}
            </button>
          </div>

          <div className="toolbar">
            <label className="file-picker" htmlFor="cbf-file">
              选择 CBF
              <input id="cbf-file" type="file" accept=".cbf" onChange={selectFile} />
            </label>
            <span className="file-name">{selectedFile?.name ?? '未选择文件'}</span>
            <button
              type="button"
              className="secondary-button"
              disabled={!selectedCategoryId || selectedFile === null || uploading}
              onClick={() => void uploadSource()}
            >
              {uploading ? '上传中' : '上传到当前分类'}
            </button>
          </div>

          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>棋谱标题</th>
                  <th>源文件</th>
                  <th>大小</th>
                  <th>状态</th>
                  <th>排序</th>
                  <th>操作</th>
                </tr>
              </thead>
              <tbody>
                {loadingSources && (
                  <tr>
                    <td colSpan={6}>源文件加载中</td>
                  </tr>
                )}
                {!loadingSources && sources.length === 0 && (
                  <tr>
                    <td colSpan={6}>当前分类还没有上传 CBF 文件</td>
                  </tr>
                )}
                {!loadingSources &&
                  sources.map((source) => (
                    <tr key={source.fileName}>
                      <td>{source.title}</td>
                      <td>{source.fileName}</td>
                      <td>{formatBytes(source.sizeBytes)}</td>
                      <td>
                        <span className={source.published ? 'status-badge published' : 'status-badge'}>
                          {source.published ? '已上架' : '已下架'}
                        </span>
                      </td>
                      <td>{source.sortOrder}</td>
                      <td>
                        <div className="row-actions">
                          <button type="button" onClick={() => void renameSource(source)}>
                            重命名
                          </button>
                          <button type="button" onClick={() => void toggleSourcePublished(source)}>
                            {source.published ? '下架' : '上架'}
                          </button>
                          <button type="button" onClick={() => void reorderSource(source)}>
                            排序
                          </button>
                          <button type="button" onClick={() => void removeSource(source)}>
                            删除
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
              </tbody>
            </table>
          </div>

          {publishResult && (
            <section className="result-panel" aria-live="polite">
              <h3>发布结果</h3>
              <dl className="result-metrics">
                <div>
                  <dt>分类</dt>
                  <dd>{publishResult.categoryCount}</dd>
                </div>
                <div>
                  <dt>成功</dt>
                  <dd>{publishResult.successCount}</dd>
                </div>
                <div>
                  <dt>失败</dt>
                  <dd>{publishResult.failureCount}</dd>
                </div>
              </dl>
              {publishResult.failures.length > 0 && (
                <ul className="failure-list">
                  {publishResult.failures.map((failure) => (
                    <li key={`${failure.sourcePath}-${failure.message}`}>
                      <strong>{failure.sourcePath}</strong>
                      <span>{failure.message}</span>
                    </li>
                  ))}
                </ul>
              )}
            </section>
          )}
        </section>
      </section>
    </main>
  );
}

function slugSourceDir(value: string): string {
  return value.trim();
}

function formatBytes(value: number): string {
  if (value < 1024) {
    return `${value} B`;
  }
  if (value < 1024 * 1024) {
    return `${(value / 1024).toFixed(1)} KB`;
  }
  return `${(value / 1024 / 1024).toFixed(1)} MB`;
}
