import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import type { AuthenticatedRequest } from '../auth/auth.types.js';
import { PrismaService } from '../prisma/prisma.service.js';

const workspaceRoleCodes = [
  'ADMIN',
  'SITE_MANAGER',
  'PROCUREMENT',
  'APPROVER',
  'ACCOUNTANT',
];

@Injectable()
export class WorkspaceAccessGuard implements CanActivate {
  constructor(private readonly prisma: PrismaService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const userId = request.user?.id;
    if (!userId) throw new UnauthorizedException('Требуется авторизация.');

    const roleAssignment = await this.prisma.userRole.findFirst({
      where: {
        userId,
        role: { code: { in: workspaceRoleCodes } },
      },
      select: { userId: true },
    });
    if (!roleAssignment) {
      throw new ForbiddenException(
        'У вашей учетной записи нет доступа к рабочему пространству.',
      );
    }

    return true;
  }
}
