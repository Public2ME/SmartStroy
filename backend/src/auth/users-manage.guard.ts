import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import type { AuthenticatedRequest } from './auth.types.js';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class UsersManageGuard implements CanActivate {
  constructor(private readonly prisma: PrismaService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const userId = request.user?.id;

    if (!userId) {
      throw new UnauthorizedException('Требуется авторизация.');
    }

    const assignment = await this.prisma.userRole.findFirst({
      where: {
        userId,
        role: {
          permissions: {
            some: { permission: { code: 'user:manage' } },
          },
        },
      },
      select: { userId: true },
    });

    if (!assignment) {
      throw new ForbiddenException('Недостаточно прав для управления пользователями.');
    }

    return true;
  }
}
