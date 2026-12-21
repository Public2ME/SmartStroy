import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { BuyerPermissionGuard } from './buyer-permission.guard.js';
import { BuyersController } from './buyers.controller.js';
import { BuyersService } from './buyers.service.js';

@Module({
  imports: [AuthModule],
  controllers: [BuyersController],
  providers: [BuyersService, BuyerPermissionGuard],
})
export class BuyersModule {}
