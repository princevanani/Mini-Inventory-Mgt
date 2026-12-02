import { HttpErrorResponse } from '@angular/common/http';
import { ApiErrorResponse } from '../models/api.models';

/** Turns any failed HTTP call into a readable message for the user. */
export function toErrorMessage(err: unknown, fallback = 'Something went wrong. Please try again.'): string {
  if (err instanceof HttpErrorResponse) {
    if (err.status === 0) {
      return 'Cannot reach the server. Check that the API is running and try again.';
    }
    const body = err.error as ApiErrorResponse | null;
    if (body && typeof body === 'object') {
      if (body.errors && body.errors.length > 0) {
        return body.errors.join(' ');
      }
      if (body.message) {
        return body.message;
      }
    }
    return `${fallback} (HTTP ${err.status})`;
  }
  return fallback;
}
