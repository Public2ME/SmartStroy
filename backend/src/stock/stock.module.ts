import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { StockPermissionGuard } from './stock-permission.guard.js';
import { StockController } from './stock.controller.js';
import { StockService } from './stock.service.js';

@Module({
  imports: [AuthModule],
  controllers: [StockController],
  providers: [StockService, StockPermissionGuard],
})
export class StockModule {}
