import { randomUUID } from 'node:crypto';
import { ArgumentsHost, Catch, ExceptionFilter, HttpException } from '@nestjs/common';
import { AccountInactiveError, ProfileNotInitializedError } from '../modules/identity/application/accounts.js';
import { AccountStorageUnavailable } from '../modules/identity/application/ports/account-storage-error.js';
import { CatalogStorageUnavailable, CatalogUnavailable } from '../modules/catalog/application/lesson-catalog.js';
import { ProgressNotInitializedError, ProgressStorageUnavailable } from '../modules/progress/application/get-lesson-progress.js';
import { LessonAttemptRejected, LessonCompletionUnavailable } from '../modules/lesson-completion/application/lesson-attempts.js';
import { InvalidLessonAnswers } from '../modules/lesson-completion/domain/lesson-scoring.js';
import { ActivityRewardRejected, ActivityRewardUnavailable } from '../modules/rewards/application/activity-rewards.js';
import { LeaderboardStorageUnavailable } from '../modules/leaderboard/application/leaderboard.js';
import { InvalidDisplayName, RankingProfileRejected } from '../modules/leaderboard/application/ranking-profile.js';
import { PilotError } from '../modules/teaching-pilot/application/administration.js';

const errors: Record<string, { status: number; message: string }> = {
  missing_token: { status: 401, message: 'Inicia sesion para continuar.' },
  invalid_token: { status: 401, message: 'Tu sesion no es valida. Vuelve a iniciar sesion.' },
  identity_unavailable: { status: 503, message: 'No pudimos verificar tu sesion. Intenta nuevamente.' },
  database_unavailable: { status: 503, message: 'Servicio temporalmente no disponible.' },
  catalog_unavailable: { status: 503, message: 'El catalogo de lecciones no esta disponible.' },
  bad_request: { status: 400, message: 'Solicitud no valida.' },
  forbidden: { status: 403, message: 'No tienes permiso para realizar esta operacion.' },
  conflict: { status: 409, message: 'La operacion no coincide con el estado actual.' },
  not_found: { status: 404, message: 'Recurso no encontrado.' },
  internal_error: { status: 500, message: 'No pudimos completar la solicitud.' },
  account_inactive: { status: 403, message: 'Tu cuenta no tiene acceso. Contacta al administrador.' },
  profile_not_initialized: { status: 404, message: 'Primero prepara tu perfil para continuar.' },
  progress_not_initialized: { status: 404, message: 'Todavia no hay una copia de tu progreso.' },
  trial_disabled: { status: 403, message: 'Tu cuenta no esta habilitada para el ensayo.' },
  lesson_not_found: { status: 404, message: 'La leccion no esta disponible en el ensayo.' },
  attempt_not_found: { status: 404, message: 'El intento no esta disponible.' },
  attempt_conflict: { status: 409, message: 'Ya se registraron otras respuestas para este intento.' },
  attempt_expired: { status: 410, message: 'El intento vencio sin confirmarse.' },
  payload_too_large: { status: 413, message: 'La solicitud supera el limite de tamano.' },
  trial_rate_limited: { status: 429, message: 'Demasiados intentos nuevos. Espera un minuto.' },
  dialogue_not_found: { status: 404, message: 'El dialogo no esta disponible en el ensayo.' },
  timed_window_closed: { status: 409, message: 'La ventana de respuestas ya termino.' },
  attempt_in_progress: { status: 409, message: 'El contrarreloj sigue en curso.' },
};

interface ErrorResponse {
  setHeader(name: string, value: string): void;
  status(code: number): ErrorResponse;
  json(body: unknown): void;
}

@Catch()
export class ApiErrorFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    let code = 'internal_error';
    if (exception instanceof AccountInactiveError) code = 'account_inactive';
    else if (exception instanceof ProfileNotInitializedError) code = 'profile_not_initialized';
    else if (exception instanceof ProgressNotInitializedError) code = 'progress_not_initialized';
    else if (exception instanceof PilotError) code = exception.code;
    else if (exception instanceof LessonAttemptRejected || exception instanceof ActivityRewardRejected ||
      exception instanceof RankingProfileRejected) code = exception.code;
    else if (exception instanceof InvalidLessonAnswers || exception instanceof InvalidDisplayName) code = 'bad_request';
    else if (exception instanceof AccountStorageUnavailable || exception instanceof CatalogStorageUnavailable ||
      exception instanceof ProgressStorageUnavailable || exception instanceof LessonCompletionUnavailable ||
      exception instanceof ActivityRewardUnavailable || exception instanceof LeaderboardStorageUnavailable) code = 'database_unavailable';
    else if (exception instanceof CatalogUnavailable) code = 'catalog_unavailable';
    else if (exception instanceof HttpException) {
      const body = exception.getResponse();
      if (typeof body === 'object' && body !== null && 'code' in body &&
          typeof body.code === 'string' && errors[body.code]?.status === exception.getStatus()) {
        code = body.code;
      } else {
        code = ({ 400: 'bad_request', 404: 'not_found', 413: 'payload_too_large',
          503: 'database_unavailable' } as Record<number, string>)[exception.getStatus()] ?? code;
      }
    }
    const response = host.switchToHttp().getResponse<ErrorResponse>();
    const requestId = randomUUID();
    response.setHeader('Cache-Control', 'no-store');
    response.setHeader('X-Request-Id', requestId);
    // Registrar solo codigo y correlacion; nunca la excepcion ni la solicitud.
    console.warn(JSON.stringify({ code, requestId }));
    response.status(errors[code].status).json({ error: { code, message: errors[code].message, requestId } });
  }
}
