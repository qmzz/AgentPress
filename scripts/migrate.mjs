/*
 * Design: github.com/qmzz
 * Coding: Codex
 *
 * Database bootstrap + migration runner. One command handles BOTH scenarios:
 *
 *   - Fresh database: applies the single consolidated baseline
 *     (migrations/0000_baseline_*.sql) that represents the cumulative result of
 *     the historical 0001..0013 chain (archived under migrations/archive/).
 *   - Existing database (already has the schema, e.g. deployed before the
 *     baseline existed): records the baseline as applied WITHOUT re-running its
 *     CREATE TABLE statements, then applies any migrations added after it.
 *
 * `RUN_MIGRATIONS` (checked by scripts/docker-entrypoint.sh) lets a container
 * skip this at boot; it defaults to true.
 */
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import postgres from 'postgres';
import { checksumOf, hasBom, stripBom } from './lib/migrate-core.mjs';

const connectionString = process.env.DATABASE_URL;
if (!connectionString) {
  console.error('DATABASE_URL not set');
  process.exit(1);
}

const migrationsDir = path.join(process.cwd(), 'migrations');
// The consolidated full-schema file. Any other *.sql in migrations/ (added
// after v0.7.1) is an incremental upgrade applied on top of it.
const BASELINE_PREFIX = '0000_baseline';
// Arbitrary but stable key: serializes concurrent migrators (the app and worker
// containers can start together). Released when this connection closes.
const ADVISORY_LOCK_KEY = 0x1a9e5f00;

const sql = postgres(connectionString, {
  max: 1,
  connect_timeout: Number.parseInt(process.env.DATABASE_CONNECT_TIMEOUT_SECONDS ?? '10', 10),
  idle_timeout: Number.parseInt(process.env.DATABASE_IDLE_TIMEOUT_SECONDS ?? '30', 10),
});

try {
  await sql`
    create table if not exists _agentpress_migrations (
      id serial primary key,
      filename varchar(255) not null unique,
      checksum varchar(64) not null,
      applied_at timestamptz default now()
    )
  `;

  // Hold the lock for the whole run so two containers booting at once cannot
  // race the baseline's CREATE TABLE statements.
  await sql`select pg_advisory_lock(${ADVISORY_LOCK_KEY})`;

  // Is the application schema already present? If `contents` exists this is an
  // existing deployment whose schema is already the cumulative baseline.
  const [{ present }] = await sql`
    select (to_regclass('public.contents') is not null) as present
  `;

  const files = (await readdir(migrationsDir))
    .filter((file) => file.endsWith('.sql'))
    .sort();

  for (const file of files) {
    const content = await readFile(path.join(migrationsDir, file), 'utf8');

    // Hashed as it sits on disk, stripped only on the way to Postgres.
    const checksum = checksumOf(content);
    const executable = stripBom(content);

    if (hasBom(content)) {
      console.warn(`Note: ${file} begins with a UTF-8 BOM; stripped before execution.`);
    }

    const [existing] = await sql`
      select checksum from _agentpress_migrations where filename = ${file}
    `;

    if (existing) {
      if (existing.checksum !== checksum) {
        throw new Error(`Migration checksum mismatch: ${file}`);
      }
      console.log(`Skipped ${file}`);
      continue;
    }

    const isBaseline = file.startsWith(BASELINE_PREFIX);
    if (isBaseline && present) {
      // Existing deployment that predates the consolidated baseline. Its tables
      // are already the cumulative result of the archived 0001..0013 chain, so
      // replaying CREATE TABLE would fail. Record it as applied, do not execute.
      await sql`
        insert into _agentpress_migrations (filename, checksum)
        values (${file}, ${checksum})
      `;
      console.log(`Stamped ${file} (existing schema detected; not re-executed)`);
      continue;
    }

    await sql.begin(async (transaction) => {
      await transaction.unsafe(executable);
      // A pg_dump-derived file runs `set_config('search_path','',false)`, which
      // hides the unqualified tracking table; reset locally before recording.
      await transaction.unsafe('SET LOCAL search_path = public, pg_catalog');
      await transaction`
        insert into _agentpress_migrations (filename, checksum)
        values (${file}, ${checksum})
      `;
    });

    // Restore the session search_path in case the file changed it session-wide.
    await sql.unsafe('SET search_path = public, pg_catalog');

    console.log(`Applied ${file}`);
  }

  console.log('Migrations complete');
} finally {
  await sql.end({ timeout: 5 });
}
