import type { Request } from 'express';

export interface AuthenticatedRequest extends Request {
  user: {
    id: string;
  };
}

export interface AuthenticatedUser {
  id: string;
  email: string;
  fullName: string;
  isActive: boolean;
  roles: Array<{
    code: string;
    name: string;
  }>;
  permissions: string[];
}
