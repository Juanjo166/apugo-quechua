const MILLISECONDS_PER_DAY = 86_400_000;
const lima = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'America/Lima', year: 'numeric', month: '2-digit', day: '2-digit',
});

function calendarDay(instant: Date): Date {
  const parts = lima.formatToParts(instant);
  const value = (type: Intl.DateTimeFormatPartTypes) => parts.find(part => part.type === type)!.value;
  // Representa la fecha civil, no el instante: permite restar dias sin offsets.
  return new Date(`${value('year').padStart(4, '0')}-${value('month')}-${value('day')}T00:00:00.000Z`);
}

function dateKey(day: Date): string {
  return day.toISOString().slice(0, 10);
}

export function lessonActivityCalendar(now: Date, previousActivityAt: Date | null, currentStreak: number) {
  if (!Number.isFinite(now.getTime()) || !Number.isSafeInteger(currentStreak) || currentStreak < 0 ||
    (previousActivityAt !== null && (!Number.isFinite(previousActivityAt.getTime()) || previousActivityAt > now))) {
    throw new Error('Estado de actividad invalido.');
  }
  const today = calendarDay(now);
  const monday = new Date(today.getTime());
  monday.setUTCDate(today.getUTCDate() - (today.getUTCDay() + 6) % 7);
  const daysSinceLast = previousActivityAt === null ? null :
    (today.getTime() - calendarDay(previousActivityAt).getTime()) / MILLISECONDS_PER_DAY;
  const streak = currentStreak === 0 ? 1 : daysSinceLast === 0 ? currentStreak :
    daysSinceLast === 1 ? currentStreak + 1 : 1;
  if (!Number.isSafeInteger(streak)) throw new Error('Racha fuera de rango.');
  return { dayKey: dateKey(today), weekKey: dateKey(monday), streak };
}
