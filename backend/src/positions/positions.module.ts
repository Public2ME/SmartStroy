import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PositionPermissionGuard } from './position-permission.guard.js';
import { PositionsController } from './positions.controller.js';
import { PositionsService } from './positions.service.js';

@Module({
  imports: [AuthModule],
  controllers: [PositionsController],
  providers: [PositionsService, PositionPermissionGuard],
})
export class PositionsModule {}
