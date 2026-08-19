/** Retries a Prisma Serializable transaction on a write-conflict (Postgres
 * SQLSTATE 40001, surfaced by Prisma as error code P2034). Needed because two
 * concurrent substitute-assignment searches can both read the same "teacher
 * is free" snapshot before either commits — Serializable isolation makes
 * Postgres abort the loser instead of letting it commit a bad read, and this
 * retries that loser instead of surfacing a 500 to the caller. */
export async function withSerializableRetry<T>(fn: () => Promise<T>, attempts = 3): Promise<T> {
  for (let i = 0; i < attempts; i++) {
    try {
      return await fn();
    } catch (err: any) {
      const isSerializationConflict = err?.code === 'P2034';
      if (!isSerializationConflict || i === attempts - 1) throw err;
    }
  }
  throw new Error('unreachable');
}
