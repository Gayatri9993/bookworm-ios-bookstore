import jwt from 'jsonwebtoken';
import { HttpError } from './errors.js';

const TOKEN_TTL = '12h';

export function signToken(userId, secret) {
  return jwt.sign({}, secret, { subject: userId, algorithm: 'HS256', expiresIn: TOKEN_TTL });
}

/** Express middleware: requires `Authorization: Bearer <jwt>` and sets req.userId. */
export function authenticate(secret) {
  return (req, _res, next) => {
    const header = req.get('authorization') ?? '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) throw new HttpError(401, 'Authentication required');
    try {
      const payload = jwt.verify(token, secret, { algorithms: ['HS256'] });
      req.userId = payload.sub;
    } catch {
      throw new HttpError(401, 'Authentication required');
    }
    next();
  };
}
