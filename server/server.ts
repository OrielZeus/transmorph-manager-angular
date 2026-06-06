import cors from 'cors';
import express from 'express';
import { execFile } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';

const app = express();
const port = Number(process.env['TRANSMORPH_API_PORT'] || 4317);
const projectRoot = resolve(process.cwd());
const defaultCsvPath = join(projectRoot, 'data', 'replacements.csv');
const runtimeRoot = join(projectRoot, 'runtime');
const powerShellRoot = join(projectRoot, 'scripts', 'powershell');
const csvHeader = [
  'enabled',
  'sourceItemId',
  'sourceName',
  'sourceUrl',
  'visualItemId',
  'visualName',
  'visualUrl',
  'slot',
  'copyDisplayId',
  'copyInventoryType',
  'copySheath',
  'note',
];

type CsvRow = Record<string, string | boolean>;

app.use(cors());
app.use(express.json({ limit: '2mb' }));

app.get('/api/status', (_req, res) => {
  const wowCandidates = ['E:\\Firestorm\\Ultimate WotLK Warmanes', 'D:\\Firestorm\\Ultimate WotLK Warmanes'];
  res.json({
    projectRoot,
    defaultCsvPath,
    csvExists: existsSync(defaultCsvPath),
    mpqExists: existsSync(join(runtimeRoot, 'mpq', 'build', 'patch-Transmorph.MPQ')),
    wowCandidates: wowCandidates.map((path) => ({ path, exists: existsSync(join(path, 'Wow.exe')) })),
  });
});

app.get('/api/csvs', (_req, res) => {
  res.json({
    files: [
      ...listCsvFiles(join(projectRoot, 'data')),
      ...listCsvFiles(join(runtimeRoot, 'csv_backups')),
    ],
  });
});

app.post('/api/csv/load', (req, res) => {
  const path = normalizePath(req.body?.path || defaultCsvPath);
  if (!existsSync(path)) {
    res.json({ path, exists: false, rows: [], message: `CSV no encontrado: ${path}` });
    return;
  }

  const rows = parseCsv(readFileSync(path, 'utf8'));
  res.json({ path, exists: true, rows, message: `CSV cargado: ${rows.length} fila(s).` });
});

app.post('/api/csv/create', (req, res) => {
  const path = normalizePath(req.body?.path || defaultCsvPath);
  if (!existsSync(path)) {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, `${csvHeader.join(',')}\r\n`, 'utf8');
  }
  const rows = parseCsv(readFileSync(path, 'utf8'));
  res.json({ path, exists: true, rows, message: `CSV listo: ${path} (${rows.length} fila(s)).` });
});

app.post('/api/csv/save', (req, res) => {
  const path = normalizePath(req.body?.path || defaultCsvPath);
  const rows = Array.isArray(req.body?.rows) ? (req.body.rows as CsvRow[]) : [];
  mkdirSync(dirname(path), { recursive: true });
  if (existsSync(path)) {
    const backupDir = join(runtimeRoot, 'csv_backups');
    mkdirSync(backupDir, { recursive: true });
    copyFileSync(path, join(backupDir, `replacements_${timestamp()}.csv`));
  }
  writeFileSync(path, toCsv(rows), 'utf8');
  res.json({ path, rows, message: `CSV guardado: ${path} (${rows.length} fila(s)).` });
});

app.post('/api/action', async (req, res) => {
  const action = String(req.body?.action || 'status');
  const wowPath = normalizePath(req.body?.wowPath || 'E:\\Firestorm\\Ultimate WotLK Warmanes');
  const csvPath = normalizePath(req.body?.csvPath || defaultCsvPath);
  const mappedAction = action === 'cache' ? 'install' : action;
  const clearCache = Boolean(req.body?.clearCache || action === 'cache' || action === 'update' || action === 'cleanup');
  const args = [
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    join(powerShellRoot, 'Update-Transmorph.ps1'),
    '-Action',
    mappedAction,
    '-WowPath',
    wowPath,
    '-ProjectRoot',
    projectRoot,
    '-ReplacementsCsv',
    csvPath,
  ];
  if (clearCache) args.push('-ClearCache');

  const result = await runPowerShell(args);
  res.json({
    ok: result.code === 0,
    code: result.code,
    command: `powershell ${args.map(quoteArg).join(' ')}`,
    output: result.output,
  });
});

app.listen(port, () => {
  console.log(`Transmorph Manager API listening on http://localhost:${port}`);
  console.log(`Project root: ${projectRoot}`);
});

function normalizePath(value: string): string {
  let path = String(value || '').trim();
  if (path.startsWith('"') && path.endsWith('"')) path = path.slice(1, -1);
  path = path.replace(/\//g, '\\').replace(/\\csv$/i, '.csv');
  return path || defaultCsvPath;
}

function listCsvFiles(root: string) {
  if (!existsSync(root)) return [];
  return readdirSync(root)
    .filter((name) => name.toLowerCase().endsWith('.csv'))
    .map((name) => {
      const path = join(root, name);
      const stats = statSync(path);
      return { path, name, bytes: stats.size, modifiedAt: stats.mtime.toISOString() };
    });
}

function splitCsvLine(line: string): string[] {
  const out: string[] = [];
  let value = '';
  let quoted = false;
  for (let i = 0; i < line.length; i += 1) {
    const ch = line[i];
    if (ch === '"' && quoted && line[i + 1] === '"') {
      value += '"';
      i += 1;
    } else if (ch === '"') {
      quoted = !quoted;
    } else if (ch === ',' && !quoted) {
      out.push(value);
      value = '';
    } else {
      value += ch;
    }
  }
  out.push(value);
  return out;
}

function parseCsv(text: string): CsvRow[] {
  const lines = text.replace(/\r/g, '').split('\n').filter((line) => line.length > 0);
  if (lines.length === 0) return [];
  const header = splitCsvLine(lines[0]);
  return lines.slice(1).map((line) => {
    const values = splitCsvLine(line);
    const row: CsvRow = {};
    header.forEach((key, index) => {
      const value = values[index] || '';
      row[key] = ['enabled', 'copyDisplayId', 'copyInventoryType', 'copySheath'].includes(key)
        ? ['true', '1', 'yes', 'on', 'si', 'sí'].includes(value.toLowerCase())
        : value;
    });
    return row;
  });
}

function toCsv(rows: CsvRow[]): string {
  const lines = [csvHeader.join(',')];
  for (const row of rows) {
    lines.push(csvHeader.map((key) => csvEscape(row[key])).join(','));
  }
  return `${lines.join('\r\n')}\r\n`;
}

function csvEscape(value: unknown): string {
  const text = String(value ?? '');
  return /[",\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

function timestamp(): string {
  const d = new Date();
  const pad = (value: number) => value.toString().padStart(2, '0');
  return `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}_${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`;
}

function runPowerShell(args: string[]): Promise<{ code: number; output: string }> {
  return new Promise((resolveRun) => {
    execFile('powershell', args, { maxBuffer: 1024 * 1024 * 10 }, (error, stdout, stderr) => {
      const err = error as (NodeJS.ErrnoException & { code?: number }) | null;
      resolveRun({ code: typeof err?.code === 'number' ? err.code : 0, output: `${stdout}${stderr}`.trim() });
    });
  });
}

function quoteArg(value: string): string {
  return /\s/.test(value) ? `"${value}"` : value;
}
