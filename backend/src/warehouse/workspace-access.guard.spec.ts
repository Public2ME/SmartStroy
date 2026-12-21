import { ForbiddenException } from '@nestjs/common';
import type { ExecutionContext } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { WorkspaceAccessGuard } from './workspace-access.guard.js';

describe('WorkspaceAccessGuard', () => {
  const prisma = {
    userRole: { findFirst: vi.fn() },
  };
  const guard = new WorkspaceAccessGuard(prisma as unknown as PrismaService);
  const context = {
    switchToHttp: () => ({
      getRequest: () => ({ user: { id: 'external-user-id' } }),
    }),
  } as unknown as ExecutionContext;

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('denies external accounts access to warehouse operations', async () => {
    prisma.userRole.findFirst.mockResolvedValue(null);

    await expect(guard.canActivate(context)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('allows users with an internal workspace role', async () => {
    prisma.userRole.findFirst.mockResolvedValue({ userId: 'staff-user-id' });

    await expect(guard.canActivate(context)).resolves.toBe(true);
    expect(prisma.userRole.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          role: {
            code: {
              in: expect.arrayContaining(['ADMIN', 'PROCUREMENT']),
            },
          },
        }),
      }),
    );
  });
});
