import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import type { AuthenticatedRequest } from '../auth/auth.types.js';
import {
  CreateRetailConsumableMovementDto,
  CreateRetailReceiptDto,
  CreateRetailShipmentDto,
  UpdateRetailPayrollBaseDto,
  UpdateRetailPayrollRecordDto,
  UpdateRetailUnitStatusDto,
} from './dto/retail-stock.dto.js';
import {
  RequireStockPermission,
  StockPermissionGuard,
} from './stock-permission.guard.js';
import { RetailStockService } from './retail-stock.service.js';

@Controller('stock/retail')
@UseGuards(JwtAuthGuard, StockPermissionGuard)
@RequireStockPermission('stock:read')
export class RetailStockController {
  constructor(private readonly retail: RetailStockService) {}

  @Get('warehouses')
  listWarehouses(@Req() request: AuthenticatedRequest) {
    return this.retail.listWarehouses(request.user.id);
  }

  @Get('units')
  listUnits(@Req() request: AuthenticatedRequest) {
    return this.retail.listUnits(request.user.id);
  }

  @Get('summary')
  getSummary(@Req() request: AuthenticatedRequest) {
    return this.retail.getSummary(request.user.id);
  }

  @Get('receipts')
  listReceipts(@Req() request: AuthenticatedRequest) {
    return this.retail.listReceipts(request.user.id);
  }

  @Post('receipts')
  @RequireStockPermission('stock:operate')
  createReceipt(
    @Body() body: CreateRetailReceiptDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.retail.createReceipt(body, request.user.id);
  }

  @Patch('units/:id/status')
  @RequireStockPermission('stock:operate')
  updateUnitStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateRetailUnitStatusDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.retail.updateUnitStatus(id, body, request.user.id);
  }

  @Get('shipments')
  listShipments(@Req() request: AuthenticatedRequest) {
    return this.retail.listShipments(request.user.id);
  }

  @Post('units/:id/shipments')
  @RequireStockPermission('stock:operate')
  createShipment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreateRetailShipmentDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.retail.createShipment(id, body, request.user.id);
  }

  @Get('consumables')
  listConsumables() {
    return this.retail.listConsumables();
  }

  @Post('consumables/:code/movements')
  @RequireStockPermission('stock:operate')
  createConsumableMovement(
    @Param('code') code: string,
    @Body() body: CreateRetailConsumableMovementDto,
  ) {
    return this.retail.createConsumableMovement(code, body);
  }

  @Get('payroll')
  @RequireStockPermission('stock:retail:payroll')
  getPayroll(@Query('month') month: string) {
    return this.retail.getPayroll(month);
  }

  @Patch('payroll/:month/base')
  @RequireStockPermission('stock:retail:payroll')
  updatePayrollBase(
    @Param('month') month: string,
    @Body() body: UpdateRetailPayrollBaseDto,
  ) {
    return this.retail.updatePayrollBase(month, body);
  }

  @Patch('payroll/:month/:employeeId')
  @RequireStockPermission('stock:retail:payroll')
  updatePayrollRecord(
    @Param('month') month: string,
    @Param('employeeId', ParseUUIDPipe) employeeId: string,
    @Body() body: UpdateRetailPayrollRecordDto,
  ) {
    return this.retail.updatePayrollRecord(month, employeeId, body);
  }
}
