// Read-only browser for the Alexandria PostgreSQL. Config via PG* env vars or DATABASE_URL.
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import pg from 'pg';

const pool = new pg.Pool({ connectionString: process.env.DATABASE_URL, max: 4,
  options: '-c default_transaction_read_only=on -c statement_timeout=10000' });
const q = (sql, p = []) => pool.query(sql, p).then(r => r.rows);
const ident = s => '"' + s.replace(/"/g, '""') + '"';

async function tables() {
  return q(`select c.relname as name, c.reltuples::bigint as approx_rows
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind='r' order by 1`);
}
async function columns(t) {
  return q(`select column_name as name, data_type as type from information_schema.columns
    where table_schema='public' and table_name=$1 order by ordinal_position`, [t]);
}
async function fks(t) {
  return q(`select a.attname as col, rc.relname as ref_table, ra.attname as ref_col
    from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_class rc on rc.oid=k.confrelid
    join pg_attribute a on a.attrelid=k.conrelid and a.attnum=k.conkey[1]
    join pg_attribute ra on ra.attrelid=k.confrelid and ra.attnum=k.confkey[1]
    where k.contype='f' and c.relname=$1 and c.relnamespace='public'::regnamespace`, [t]);
}
async function referencedBy(t) {
  return q(`select c.relname as table, a.attname as col
    from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_class rc on rc.oid=k.confrelid
    join pg_attribute a on a.attrelid=k.conrelid and a.attnum=k.conkey[1]
    where k.contype='f' and rc.relname=$1 and rc.relnamespace='public'::regnamespace`, [t]);
}
async function rows(t, { page, size, search, col, val, sort, dir }) {
  const cols = await columns(t);
  const names = cols.map(c => c.name);
  const where = [], params = [];
  if (col && names.includes(col) && val !== undefined) { params.push(val); where.push(`${ident(col)}::text = $${params.length}`); }
  if (search) { params.push('%' + search + '%'); where.push('(' + names.map(n => `${ident(n)}::text ilike $${params.length}`).join(' or ') + ')'); }
  const w = where.length ? 'where ' + where.join(' and ') : '';
  const order = names.includes(sort) ? `order by ${ident(sort)} ${dir === 'desc' ? 'desc' : 'asc'}` : '';
  const total = (await q(`select count(*)::int n from ${ident(t)} ${w}`, params))[0].n;
  const data = await q(`select * from ${ident(t)} ${w} ${order} limit ${size} offset ${page * size}`, params);
  return { columns: cols, total, rows: data, fks: await fks(t), referencedBy: await referencedBy(t) };
}

const json = (res, code, body) => { res.writeHead(code, { 'content-type': 'application/json' }); res.end(JSON.stringify(body)); };
export const server = http.createServer(async (req, res) => {
  const u = new URL(req.url, 'http://x');
  try {
    if (u.pathname === '/api/tables') return json(res, 200, await tables());
    const m = u.pathname.match(/^\/api\/tables\/([^/]+)$/);
    if (m) {
      const t = decodeURIComponent(m[1]);
      if (!(await tables()).some(x => x.name === t)) return json(res, 404, { error: 'unknown table' });
      const g = k => u.searchParams.get(k) ?? undefined;
      return json(res, 200, await rows(t, { page: Math.max(0, +g('page') || 0), size: Math.min(200, +g('size') || 50),
        search: g('search'), col: g('col'), val: g('val'), sort: g('sort'), dir: g('dir') }));
    }
    if (u.pathname === '/' ) {
      res.writeHead(200, { 'content-type': 'text/html' });
      return res.end(await readFile(fileURLToPath(new URL('./public/index.html', import.meta.url))));
    }
    json(res, 404, { error: 'not found' });
  } catch (e) { json(res, 500, { error: e.message }); }
});
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = +process.env.PORT || 3000;
  server.listen(port, process.env.HOST || '127.0.0.1', () => console.log(`http://127.0.0.1:${port}`));
}
