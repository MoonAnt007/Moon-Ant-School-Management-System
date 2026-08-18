export class ApiError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export const badRequest = (msg: string) => new ApiError(400, msg);
export const unauthorized = (msg = 'unauthorized') => new ApiError(401, msg);
export const forbidden = (msg = 'not authorized') => new ApiError(403, msg);
export const notFound = (msg = 'not found') => new ApiError(404, msg);
export const conflict = (msg: string) => new ApiError(409, msg);
