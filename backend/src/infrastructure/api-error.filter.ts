import { randomUUID } from 'node:crypto';
import { ArgumentsHost, Catch, ExceptionFilter, HttpException } from '@nestjs/common';
import { AccountInactiveError, ProfileNotInitializedError } from '../modules/identity/application/accounts.js';
import { AccountStorageUnavailable } from '../modules/identity/application/ports/account-storage-error.js';
import { CatalogStorageUnavailable, CatalogUnavailable } from '../modules/catalog/application/lesson-catalog.js';
import { ProgressNotInitializedError, ProgressStorageUnavailable } from '../modules/progress/application/get-lesson-progress.js';

const errors: Record<string, { status: number; message: string }> = {
  missing_token: { status: 401, message: 'Inicia sesion para continuar.' },
  invalid_token: { status: 401, message: 'Tu sesion no es valida. Vuelve a iniciar sesion.' },
  identity_unavailable: { status: 503, message: 'No pudimos verificar tu sesion. Intenta nuevamente.' },
  database_unavailable: { status: 503, message: 'Servicio temporalmente no disponible.' },
  catalog_unavailable: { status: 503, message: 'El catalogo de lecciones no esta disponible.' },
  bad_request: { status: 400, message: 'Solicitud no valida.' },
  not_found: { status: 404, message: 'Recurso no encontrado.' },
  internal_error: { status: 500, message: 'No pudimos completar la solicitud.' },
  account_inactive: { status: 403, message: 'Tu cuenta no tiene acceso. Contacta al administrador.' },
  profile_not_initialized: { status: 404, message: 'Primero prepara tu perfil para continuar.' },
  progress_not_initialized: { status: 404, message: 'Todavia no hay una copia de tu progreso.' },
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
    else if (exception instanceof AccountStorageUnavailable || exception instanceof CatalogStorageUnavailable ||
      exception instanceof ProgressStorageUnavailable) code = 'database_unavailable';
    else if (exception instanceof CatalogUnavailable) code = 'catalog_unavailable';
    else if (exception instanceof HttpException) {
      const body = exception.getResponse();
      if (typeof body === 'object' && body !== null && 'code' in body &&
          typeof body.code === 'string' && errors[body.code]?.status === exception.getStatus()) {
        code = body.code;
      } else {
        code = ({ 400: 'bad_request', 404: 'not_found', 503: 'database_unavailable' } as Record<number, string>)[exception.getStatus()] ?? code;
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
