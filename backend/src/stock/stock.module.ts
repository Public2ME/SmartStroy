import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { StockPermissionGuard } from './stock-permission.guard.js';
import { StockController } from './stock.controller.js';
import { StockService } from './stock.service.js';
import { RetailStockController } from './retail-stock.controller.js';
import { RetailStockService } from './retail-stock.service.js';

@Module({
  imports: [AuthModule],
  controllers: [StockController, RetailStockController],
  providers: [StockService, RetailStockService, StockPermissionGuard],
})
export class StockModule {}
