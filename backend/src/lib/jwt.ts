import jwt from 'jsonwebtoken';

const JWT_SECRET = process.env.JWT_SECRET!;
if (!JWT_SECRET) throw new Error('JWT_SECRET is not set');

export type JwtPayload = {
  sub: string; // profile id, or platform_admins id when role is super_admin
  role: 'parent' | 'teacher' | 'admin' | 'super_admin';
  // Absent for super_admin — a platform admin isn't scoped to one school.
  schoolId?: string;
};

export function signToken(payload: JwtPayload): string {
  return jwt.sign(payload, JWT_SECRET, { expiresIn: '30d' });
}

export function verifyToken(token: string): JwtPayload {
  return jwt.verify(token, JWT_SECRET) as JwtPayload;
}
