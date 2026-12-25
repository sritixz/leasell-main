export default function Pagination({ page, pages, onPage }) {
  if (pages <= 1) return null;
  return (
    <div className="pagination">
      <button disabled={page === 1} onClick={() => onPage(page - 1)}>← Prev</button>
      <span>{page} / {pages}</span>
      <button disabled={page === pages} onClick={() => onPage(page + 1)}>Next →</button>
    </div>
  );
}
