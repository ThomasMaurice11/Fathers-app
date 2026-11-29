const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

export function cairoTodayISO(): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Africa/Cairo" }).format(new Date());
}

export function parseStrictISODate(
  value: string
): { ok: true; date: string } | { ok: false; error: string } {
  if (!ISO_DATE_RE.test(value)) {
    return { ok: false, error: "date must be YYYY-MM-DD" };
  }
  const [y, m, d] = value.split("-").map(Number);
  const dt = new Date(y, m - 1, d);
  if (dt.getFullYear() !== y || dt.getMonth() !== m - 1 || dt.getDate() !== d) {
    return { ok: false, error: "date must be a valid date" };
  }
  return { ok: true, date: value };
}

export function parseOptionalEndDate(
  value: unknown
): { ok: true; date: string | null | undefined } | { ok: false; error: string } {
  if (value === undefined) {
    return { ok: true, date: undefined };
  }
  if (value === null || value === "") {
    return { ok: true, date: null };
  }
  if (typeof value !== "string") {
    return { ok: false, error: "end_date must be a date (YYYY-MM-DD) or null" };
  }
  const parsed = parseStrictISODate(value.trim());
  if (!parsed.ok) return { ok: false, error: "end_date must be a valid date (YYYY-MM-DD)" };
  return { ok: true, date: parsed.date };
}

export function assertEndOnOrAfterStart(
  start: string,
  end: string | null | undefined
): { ok: true } | { ok: false; error: string } {
  if (end == null || end === "") return { ok: true };
  if (end < start) {
    return { ok: false, error: "end_date must not be before the start date" };
  }
  return { ok: true };
}

/** Event covers `day` when start <= day AND coalesce(end_date, start) >= day. */
export function applyEventDayOverlapFilter<T extends { lte: (c: string, v: string) => T; or: (f: string) => T }>(
  query: T,
  day: string
): T {
  return query
    .lte("notification_date", day)
    .or(`end_date.gte.${day},and(end_date.is.null,notification_date.gte.${day})`);
}

/** Overlap with calendar month [monthStart, monthEndExclusive). */
export function applyEventMonthOverlapFilter<
  T extends { lt: (c: string, v: string) => T; or: (f: string) => T },
>(query: T, monthStart: string, monthEndExclusive: string): T {
  return query
    .lt("notification_date", monthEndExclusive)
    .or(`end_date.gte.${monthStart},and(end_date.is.null,notification_date.gte.${monthStart})`);
}