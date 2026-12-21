import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { AuthenticatedRequest } from '../auth/auth.types.js';
import { PrismaService } from '../prisma/prisma.service.js';

const supplierPermissionKey = 'supplier.permission';

export const RequireSupplierPermission = (permission: string) =>
  SetMetadata(supplierPermissionKey, permission);

@Injectable()
export class SupplierPermissionGuard implements CanActivate {
  constructor(
    private readonly prisma: PrismaService,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const userId = request.user?.id;
    if (!userId) throw new UnauthorizedException('Требуется авторизация.');

    const permission = this.reflector.getAllAndOverride<string>(
      supplierPermissionKey,
      [context.getHandler(), context.getClass()],
    );
    if (!permission) {
      throw new ForbiddenException('Для операции не задано разрешение.');
    }

    const assignment = await this.prisma.userRole.findFirst({
      where: {
        userId,
        role: {
          permissions: {
            some: { permission: { code: permission } },
          },
        },
      },
      select: { userId: true },
    });
    if (!assignment) {
      throw new ForbiddenException(
        'Недостаточно прав для работы с поставщиками.',
      );
    }
    return true;
  }
}
