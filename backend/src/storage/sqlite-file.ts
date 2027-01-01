import type { DatabaseSync } from "node:sqlite";

type Value = string | number | null;

/**
 * One file on the disk of this server. Whoever gets an answer relies on it, so
 * what was written survives a power cut.
 */
export class SqliteFile {
  private readonly database: DatabaseSync;

  /** `:memory:` keeps nothing. It is only for tests. */
  constructor(path: string) {
    // Jest 29 does not find this module with an import.
    const { DatabaseSync } = process.getBuiltinModule("node:sqlite");
    this.database = new DatabaseSync(path);
    this.database.exec(`
      PRAGMA journal_mode = WAL;
      PRAGMA synchronous = FULL;
      PRAGMA busy_timeout = 5000;
      PRAGMA foreign_keys = ON;
    `);
  }

  close(): void {
    this.database.close();
  }

  create(tables: string): void {
    this.database.exec(tables);
  }

  /** Keeps all of it or nothing. */
  atOnce<T>(work: () => T): T {
    this.database.exec("BEGIN IMMEDIATE");
    try {
      const result = work();
      this.database.exec("COMMIT");
      return result;
    } catch (error) {
      if (this.database.isTransaction) this.database.exec("ROLLBACK");
      throw error;
    }
  }

  run(sql: string, values: Value[] = []): void {
    this.database.prepare(sql).run(...values);
  }

  get<T>(sql: string, values: Value[] = []): T | undefined {
    return this.database.prepare(sql).get(...values) as T | undefined;
  }

  all<T>(sql: string, values: Value[] = []): T[] {
    return this.database.prepare(sql).all(...values) as T[];
  }
}
