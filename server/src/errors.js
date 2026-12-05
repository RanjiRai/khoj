// Errors with an HTTP status and a message the app can show to the user.
class ApiError extends Error {
  constructor(status, message, code) {
    super(message);
    this.status = status;
    this.code = code || ({ 400: 'invalid-argument', 401: 'unauthenticated', 403: 'permission-denied', 404: 'not-found', 409: 'already-exists' }[status] || 'error');
  }
}

const bad = (msg) => new ApiError(400, msg);
const denied = (msg = 'You don’t have permission to do this.') => new ApiError(403, msg);
const notFound = (msg = 'Not found.') => new ApiError(404, msg);

/** Wraps an async route so thrown errors reach the error handler. */
const h = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

module.exports = { ApiError, bad, denied, notFound, h };
