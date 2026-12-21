import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { WarehouseController } from './warehouse.controller.js';
import { WarehouseService } from './warehouse.service.js';
import { WorkspaceAccessGuard } from './workspace-access.guard.js';

@Module({
  imports: [AuthModule],
  controllers: [WarehouseController],
  providers: [WarehouseService, WorkspaceAccessGuard],
})
export class WarehouseModule {}
