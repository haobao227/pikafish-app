export function PlaceholderPage({
  title,
  description
}: {
  title: string;
  description: string;
}) {
  return (
    <main className="page-stack">
      <header className="page-header">
        <div>
          <p className="eyebrow">Coming Next</p>
          <h1>{title}</h1>
        </div>
      </header>
      <section className="work-panel">
        <h2>功能预留</h2>
        <p>{description}</p>
      </section>
    </main>
  );
}
