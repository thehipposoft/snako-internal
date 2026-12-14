// Formatea una fecha YYYY-MM-DD (lo que devuelven Postgres/Supabase) a DD/MM/AAAA, el
// formato que usa Snacko. Trabaja directo sobre el string en vez de pasar por `Date` para
// evitar corrimientos de zona horaria (un `new Date("2026-12-14")` se interpreta como
// medianoche UTC, y formatearlo con la zona horaria local del navegador puede mostrar el
// día anterior).
export function formatFechaARG(iso: string | null | undefined): string {
  if (!iso) return "—";
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso);
  if (!m) return iso;
  const [, yyyy, mm, dd] = m;
  return `${dd}/${mm}/${yyyy}`;
}
