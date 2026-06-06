import { CommonModule } from '@angular/common';
import { HttpClient } from '@angular/common/http';
import { Component, OnInit, inject } from '@angular/core';
import { FormsModule } from '@angular/forms';

type CsvRow = {
  enabled: boolean;
  sourceItemId: string;
  sourceName: string;
  sourceUrl: string;
  visualItemId: string;
  visualName: string;
  visualUrl: string;
  slot: string;
  copyDisplayId: boolean;
  copyInventoryType: boolean;
  copySheath: boolean;
  note: string;
};

type CsvFile = {
  path: string;
  name: string;
  bytes: number;
  modifiedAt: string;
};

type StatusResponse = {
  projectRoot: string;
  defaultCsvPath: string;
  csvExists: boolean;
  mpqExists: boolean;
  wowCandidates: Array<{ path: string; exists: boolean }>;
};

type CsvResponse = {
  path: string;
  exists: boolean;
  rows: CsvRow[];
  message: string;
};

type ActionResponse = {
  ok: boolean;
  code: number;
  command: string;
  output: string;
};

@Component({
  selector: 'app-root',
  imports: [CommonModule, FormsModule],
  templateUrl: './app.html',
  styleUrl: './app.css',
})
export class App implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly api = 'http://127.0.0.1:4317/api';

  projectRoot = '';
  csvPath = '';
  wowPath = 'E:\\Firestorm\\Ultimate WotLK Warmanes';
  rows: CsvRow[] = [];
  csvFiles: CsvFile[] = [];
  logs: string[] = [];
  busy = false;
  showNewRowModal = false;
  statusCards = [
    { label: 'CSV', value: 'Sin revisar' },
    { label: 'MPQ', value: 'Sin revisar' },
    { label: 'WoW', value: 'Sin revisar' },
  ];

  newRow: CsvRow = this.blankRow();

  readonly slots = [
    ['head', 'Cabeza'],
    ['shoulder', 'Hombros'],
    ['back', 'Espalda'],
    ['chest', 'Pecho'],
    ['shirt', 'Camisa'],
    ['tabard', 'Tabardo'],
    ['wrist', 'Munecas'],
    ['hands', 'Manos'],
    ['waist', 'Cintura'],
    ['legs', 'Piernas'],
    ['feet', 'Pies'],
    ['main', 'Arma principal'],
    ['off', 'Offhand / Escudo'],
    ['ranged', 'Distancia'],
  ];

  ngOnInit(): void {
    this.log('Iniciando manager Angular...');
    this.refreshStatus();
    this.refreshCsvList();
  }

  refreshStatus(): void {
    this.log('Consultando estado local...');
    this.http.get<StatusResponse>(`${this.api}/status`).subscribe({
      next: (status) => {
        this.projectRoot = status.projectRoot;
        this.csvPath = this.csvPath || status.defaultCsvPath;
        const wow = status.wowCandidates.find((candidate) => candidate.exists);
        if (wow) this.wowPath = wow.path;
        this.statusCards = [
          { label: 'CSV', value: status.csvExists ? 'Encontrado' : 'No existe' },
          { label: 'MPQ', value: status.mpqExists ? 'Construido' : 'Pendiente' },
          { label: 'WoW', value: wow ? `OK: ${wow.path}` : 'No detectado' },
        ];
        this.log(`Estado listo. Proyecto: ${status.projectRoot}`);
        this.loadCsv();
      },
      error: (error) => this.logError('No se pudo consultar el backend', error),
    });
  }

  refreshCsvList(): void {
    this.log('Buscando CSVs en data y backups...');
    this.http.get<{ files: CsvFile[] }>(`${this.api}/csvs`).subscribe({
      next: (response) => {
        this.csvFiles = response.files;
        this.log(`CSVs encontrados: ${response.files.length}`);
      },
      error: (error) => this.logError('No se pudo listar CSVs', error),
    });
  }

  selectCsv(path: string): void {
    this.csvPath = path;
    this.log(`CSV seleccionado: ${path}`);
    this.loadCsv();
  }

  loadCsv(): void {
    if (!this.csvPath) {
      this.log('No hay ruta CSV todavia.');
      return;
    }
    this.log(`Buscando CSV: ${this.csvPath}`);
    this.http.post<CsvResponse>(`${this.api}/csv/load`, { path: this.csvPath }).subscribe({
      next: (response) => {
        this.csvPath = response.path;
        this.rows = response.rows;
        this.log(response.message);
      },
      error: (error) => this.logError('Error cargando CSV', error),
    });
  }

  createCsv(): void {
    this.log(`Creando o cargando CSV: ${this.csvPath || '(ruta por defecto)'}`);
    this.http.post<CsvResponse>(`${this.api}/csv/create`, { path: this.csvPath }).subscribe({
      next: (response) => {
        this.csvPath = response.path;
        this.rows = response.rows;
        this.log(response.message);
        this.refreshCsvList();
      },
      error: (error) => this.logError('Error creando CSV', error),
    });
  }

  saveCsv(): void {
    this.log(`Guardando CSV: ${this.csvPath}`);
    this.http.post<CsvResponse>(`${this.api}/csv/save`, { path: this.csvPath, rows: this.rows }).subscribe({
      next: (response) => {
        this.csvPath = response.path;
        this.rows = response.rows;
        this.log(response.message);
        this.refreshCsvList();
      },
      error: (error) => this.logError('Error guardando CSV', error),
    });
  }

  runAction(action: string, label: string): void {
    this.busy = true;
    this.log(`Preparando accion: ${label}`);
    const execute = (): void => {
      this.http.post<ActionResponse>(`${this.api}/action`, {
        action,
        wowPath: this.wowPath,
        csvPath: this.csvPath,
      }).subscribe({
        next: (response) => {
          this.log(`Comando: ${response.command}`);
          if (response.output) this.logBlock(response.output);
          this.log(response.ok ? `Accion completada: ${label}` : `Accion con error (${response.code}): ${label}`);
          this.busy = false;
          this.refreshStatus();
        },
        error: (error) => {
          this.logError(`Error ejecutando ${label}`, error);
          this.busy = false;
        },
      });
    };

    if (action === 'status') {
      execute();
      return;
    }

    this.log(`Guardando CSV antes de ejecutar: ${label}`);
    this.http.post<CsvResponse>(`${this.api}/csv/save`, { path: this.csvPath, rows: this.rows }).subscribe({
      next: (response) => {
        this.csvPath = response.path;
        this.rows = response.rows;
        this.log(response.message);
        execute();
      },
      error: (error) => {
        this.logError(`Accion cancelada, no se pudo guardar CSV para ${label}`, error);
        this.busy = false;
      },
    });
  }

  addRow(): void {
    this.rows = [...this.rows, { ...this.newRow }];
    this.newRow = this.blankRow();
    this.showNewRowModal = false;
    this.log(`Fila agregada. Total: ${this.rows.length}`);
  }

  openNewRowModal(): void {
    this.newRow = this.blankRow();
    this.showNewRowModal = true;
    this.log('Abriendo modal de nuevo reemplazo.');
  }

  closeNewRowModal(): void {
    this.showNewRowModal = false;
    this.log('Modal de nuevo reemplazo cerrado.');
  }

  deleteRow(index: number): void {
    this.rows = this.rows.filter((_row, rowIndex) => rowIndex !== index);
    this.log(`Fila eliminada. Total: ${this.rows.length}`);
  }

  setAll(enabled: boolean): void {
    this.rows = this.rows.map((row) => ({ ...row, enabled }));
    this.log(enabled ? 'Todas las filas activadas.' : 'Todas las filas desactivadas.');
  }

  trackByIndex(index: number): number {
    return index;
  }

  private blankRow(): CsvRow {
    return {
      enabled: true,
      sourceItemId: '',
      sourceName: '',
      sourceUrl: '',
      visualItemId: '',
      visualName: '',
      visualUrl: '',
      slot: 'main',
      copyDisplayId: true,
      copyInventoryType: false,
      copySheath: false,
      note: '',
    };
  }

  private log(message: string): void {
    const stamp = new Date().toLocaleTimeString();
    this.logs = [`[${stamp}] ${message}`, ...this.logs].slice(0, 250);
  }

  private logBlock(block: string): void {
    for (const line of block.split(/\r?\n/).filter(Boolean).reverse()) {
      this.logs = [`    ${line}`, ...this.logs].slice(0, 250);
    }
  }

  private logError(prefix: string, error: unknown): void {
    const detail = typeof error === 'object' && error && 'message' in error
      ? String((error as { message: unknown }).message)
      : JSON.stringify(error);
    this.log(`${prefix}: ${detail}`);
  }
}
