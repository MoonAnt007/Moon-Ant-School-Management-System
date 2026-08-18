import { Decimal } from '@prisma/client/runtime/library';

/** Postgres `date` columns come back from Prisma as JS Date objects at
 * midnight UTC; PostgREST (and every Flutter repository) expects a plain
 * "YYYY-MM-DD" string instead. */
export function dateOnly(d: Date | null | undefined): string | null {
  if (!d) return null;
  return d.toISOString().slice(0, 10);
}

/** Postgres `time` columns come back as a JS Date on the 1970-01-01 epoch —
 * only the time-of-day portion is meaningful. Flutter repositories expect
 * "HH:MM:SS". */
export function timeOnly(d: Date | null | undefined): string | null {
  if (!d) return null;
  return d.toISOString().slice(11, 19);
}

/** Prisma Decimal -> plain JS number, matching PostgREST's numeric-as-number
 * JSON encoding (Flutter repositories do `(row['x'] as num)`). */
export function num(d: Decimal | number | null | undefined): number | null {
  if (d === null || d === undefined) return null;
  return d instanceof Decimal ? d.toNumber() : Number(d);
}
