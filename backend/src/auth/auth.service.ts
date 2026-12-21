import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import * as argon2 from 'argon2';
import { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { AuthenticatedUser } from './auth.types.js';
import { RegisterDto } from './dto/register.dto.js';

const userAccessInclude = {
  roles: {
    include: {
      role: {
        include: {
          permissions: {
            include: { permission: true },
          },
        },
      },
    },
  },
} as const;

type UserWithAccess = Prisma.UserGetPayload<{
  include: typeof userAccessInclude;
}>;

const refreshLifetimeMs = 30 * 24 * 60 * 60 * 1000;

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
  ) {}

  async register(input: RegisterDto) {
    try {
      await this.prisma.user.create({
        data: {
          email: input.email.trim().toLowerCase(),
          fullName: input.fullName.trim(),
          passwordHash: await argon2.hash(input.password, {
            type: argon2.argon2id,
          }),
          accountType: input.accountType,
          companyName: input.companyName?.trim() || null,
          taxId: input.taxId?.trim() || null,
          registrationCountry: input.registrationCountry ?? 'RB',
          phone: input.phone.trim(),
          isActive: false,
        },
      });

      return {
        success: true,
        message: 'Заявка отправлена на проверку администратору.',
      };
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        throw new ConflictException(
          'Пользователь с таким email уже существует.',
        );
      }

      throw error;
    }
  }

  async login(email: string, password: string) {
    const user = await this.prisma.user.findUnique({
      where: { email: email.trim().toLowerCase() },
      include: userAccessInclude,
    });

    if (
      !user ||
      !user.isActive ||
      !(await argon2.verify(user.passwordHash, password))
    ) {
      throw new UnauthorizedException('Неверный email или пароль.');
    }

    await this.prisma.user.update({
      where: { id: user.id },
      data: { lastLoginAt: new Date() },
    });

    return this.createSession(user);
  }

  async refresh(rawRefreshToken: string) {
    const now = new Date();
    const tokenHash = this.hashToken(rawRefreshToken);
    const stored = await this.prisma.refreshToken.findFirst({
      where: {
        tokenHash,
        revokedAt: null,
        expiresAt: { gt: now },
      },
      include: {
        user: { include: userAccessInclude },
      },
    });

    if (!stored || !stored.user.isActive) {
      throw new UnauthorizedException('Refresh-токен недействителен.');
    }

    const claimed = await this.prisma.refreshToken.updateMany({
      where: {
        id: stored.id,
        revokedAt: null,
        expiresAt: { gt: now },
      },
      data: { revokedAt: now },
    });

    if (claimed.count !== 1) {
      throw new UnauthorizedException('Refresh-токен уже использован.');
    }

    return this.createSession(stored.user, stored.familyId);
  }

  async logout(rawRefreshToken: string): Promise<void> {
    await this.prisma.refreshToken.updateMany({
      where: {
        tokenHash: this.hashToken(rawRefreshToken),
        revokedAt: null,
      },
      data: { revokedAt: new Date() },
    });
  }

  async getCurrentUser(userId: string): Promise<AuthenticatedUser> {
    const user = await this.prisma.user.findUnique({
      where: { id: userId, isActive: true },
      include: userAccessInclude,
    });

    if (!user) {
      throw new UnauthorizedException('Сессия недействительна.');
    }

    return this.toAuthenticatedUser(user);
  }

  private async createSession(
    user: UserWithAccess,
    familyId: string = randomUUID(),
  ) {
    const accessToken = await this.jwt.signAsync({ sub: user.id });
    const refreshToken = randomBytes(48).toString('base64url');

    await this.prisma.refreshToken.create({
      data: {
        userId: user.id,
        familyId,
        tokenHash: this.hashToken(refreshToken),
        expiresAt: new Date(Date.now() + refreshLifetimeMs),
      },
    });

    return {
      accessToken,
      refreshToken,
      user: this.toAuthenticatedUser(user),
    };
  }

  private toAuthenticatedUser(user: UserWithAccess): AuthenticatedUser {
    const roles = user.roles.map(({ role }) => ({
      code: role.code,
      name: role.name,
    }));
    const permissions = [
      ...new Set(
        user.roles.flatMap(({ role }) =>
          role.permissions.map(({ permission }) => permission.code),
        ),
      ),
    ];

    return {
      id: user.id,
      email: user.email,
      fullName: user.fullName,
      isActive: user.isActive,
      roles,
      permissions,
    };
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
