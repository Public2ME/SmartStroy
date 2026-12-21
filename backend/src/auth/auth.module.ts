import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { JwtAuthGuard } from './jwt-auth.guard.js';
import { UsersManageGuard } from './users-manage.guard.js';
import { requiredEnv } from '../prisma/required-env.js';

@Module({
  imports: [
    JwtModule.registerAsync({
      useFactory: () => {
        const secret = requiredEnv('JWT_SECRET');
        if (Buffer.byteLength(secret) < 32) {
          throw new Error('JWT_SECRET must be at least 32 bytes long.');
        }

        return {
          secret,
          signOptions: { expiresIn: '15m' },
        };
      },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtAuthGuard, UsersManageGuard],
  exports: [JwtModule, AuthService, JwtAuthGuard, UsersManageGuard],
})
export class AuthModule {}
