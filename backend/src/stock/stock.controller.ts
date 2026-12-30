import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Req,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import type { AuthenticatedRequest } from '../auth/auth.types.js';
import { CreateStockCategoryDto } from './dto/create-stock-category.dto.js';
import {
  CreateMbpIssueBatchDto,
  CreateMbpIssueDto,
} from './dto/create-mbp-issue.dto.js';
import { CreateMbpReceiptDto } from './dto/create-mbp-receipt.dto.js';
import { UpdateMbpItemDto } from './dto/update-mbp-item.dto.js';
import { CreateStockItemDto } from './dto/create-stock-item.dto.js';
import { CreateStockIssueDto } from './dto/create-stock-issue.dto.js';
import {
  ConfirmStockShipmentDto,
  CreateStockShipmentDto,
  UpdateShipmentTtnDetailsDto,
} from './dto/create-stock-shipment.dto.js';
import { CreateStockReceiptDto } from './dto/create-stock-receipt.dto.js';
import { CreateStockWarehouseDto } from './dto/create-stock-warehouse.dto.js';
import { UpdateStockShipmentPricingDto } from './dto/create-stock-shipment.dto.js';
import { UpdateStockCategoryDto } from './dto/update-stock-category.dto.js';
import { UpdateStockItemDto } from './dto/update-stock-item.dto.js';
import { UpdateStockWarehouseDto } from './dto/update-stock-warehouse.dto.js';
import {
  RequireStockPermission,
  StockPermissionGuard,
} from './stock-permission.guard.js';
import { StockService } from './stock.service.js';
import type { UploadedStockImage } from './stock-image.storage.js';

@Controller('stock')
@UseGuards(JwtAuthGuard, StockPermissionGuard)
@RequireStockPermission('stock:read')
export class StockController {
  constructor(private readonly stock: StockService) {}

  @Get('categories')
  listCategories() {
    return this.stock.listCategories();
  }

  @Get('overview')
  getInventoryOverview() {
    return this.stock.getInventoryOverview();
  }

  @Post('categories')
  @RequireStockPermission('stock:write')
  @UseInterceptors(
    FileInterceptor('image', { limits: { fileSize: 5 * 1024 * 1024 } }),
  )
  createCategory(
    @Body() body: CreateStockCategoryDto,
    @UploadedFile() file?: UploadedStockImage,
  ) {
    return this.stock.createCategory(body, file);
  }

  @Patch('categories/:id')
  @RequireStockPermission('stock:write')
  @UseInterceptors(
    FileInterceptor('image', { limits: { fileSize: 5 * 1024 * 1024 } }),
  )
  updateCategory(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockCategoryDto,
    @UploadedFile() file?: UploadedStockImage,
  ) {
    return this.stock.updateCategory(id, body, file);
  }

  @Delete('categories/:id')
  @RequireStockPermission('stock:write')
  removeCategory(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeCategory(id);
  }

  @Get('categories/:id/items')
  listItems(
    @Param('id', ParseUUIDPipe) id: string,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.listItems(id, request.user.id);
  }

  @Post('categories/:id/items')
  @RequireStockPermission(['stock:write', 'stock:item:manage'])
  createItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreateStockItemDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.createItem(id, body, request.user.id);
  }

  @Patch('items/:id')
  @RequireStockPermission(['stock:write', 'stock:item:manage'])
  updateItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockItemDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.updateItem(id, body, request.user.id);
  }

  @Delete('items/:id')
  @RequireStockPermission(['stock:write', 'stock:item:manage'])
  removeItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.removeItem(id, request.user.id);
  }

  @Get('suppliers')
  listSuppliers() {
    return this.stock.listSuppliers();
  }

  @Get('warehouses')
  @RequireStockPermission('warehouse:manage')
  listWarehouses() {
    return this.stock.listWarehouses();
  }

  @Get('warehouse-options')
  listWarehouseOptions() {
    return this.stock.listWarehouseOptions();
  }

  @Get('storekeepers')
  listStorekeepers() {
    return this.stock.listStorekeepers();
  }

  @Post('warehouses')
  @RequireStockPermission('warehouse:manage')
  createWarehouse(@Body() body: CreateStockWarehouseDto) {
    return this.stock.createWarehouse(body);
  }

  @Patch('warehouses/:id')
  @RequireStockPermission('warehouse:manage')
  updateWarehouse(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockWarehouseDto,
  ) {
    return this.stock.updateWarehouse(id, body);
  }

  @Delete('warehouses/:id')
  @RequireStockPermission('warehouse:manage')
  removeWarehouse(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeWarehouse(id);
  }

  @Post('receipts')
  @RequireStockPermission('stock:operate')
  receive(
    @Body() body: CreateStockReceiptDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.receive(body, request.user.id);
  }

  @Post('issues')
  @RequireStockPermission('stock:operate')
  issue(
    @Body() body: CreateStockIssueDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.issue(body, request.user.id);
  }

  @Get('mbp')
  @RequireStockPermission('stock:mbp:manage')
  listMbpItems() {
    return this.stock.listMbpItems();
  }

  @Patch('mbp/:id')
  @RequireStockPermission('stock:mbp:manage')
  updateMbpItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateMbpItemDto,
  ) {
    return this.stock.updateMbpItem(id, body);
  }

  @Delete('mbp/:id')
  @RequireStockPermission('stock:mbp:manage')
  removeMbpItem(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeMbpItem(id);
  }

  @Get('mbp/employees')
  @RequireStockPermission('stock:mbp:manage')
  listMbpEmployees() {
    return this.stock.listMbpEmployees();
  }

  @Get('mbp/issues')
  @RequireStockPermission('stock:mbp:manage')
  listMbpIssues() {
    return this.stock.listMbpIssues();
  }

  @Get('mbp/movements')
  @RequireStockPermission('stock:mbp:manage')
  listMbpMovements() {
    return this.stock.listMbpMovements();
  }

  @Post('mbp/receipts')
  @RequireStockPermission('stock:mbp:manage')
  receiveMbp(
    @Body() body: CreateMbpReceiptDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.receiveMbp(body, request.user.id);
  }

  @Post('mbp/issues')
  @RequireStockPermission('stock:mbp:manage')
  issueMbp(
    @Body() body: CreateMbpIssueDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.issueMbp(body, request.user.id);
  }

  @Post('mbp/issues/bulk')
  @RequireStockPermission('stock:mbp:manage')
  issueMbpBatch(
    @Body() body: CreateMbpIssueBatchDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.issueMbpBatch(body, request.user.id);
  }

  @Get('shipment-items')
  listShipmentItems() {
    return this.stock.listShipmentItems();
  }

  @Get('shipment-buyers')
  @RequireStockPermission('stock:operate')
  listShipmentBuyers() {
    return this.stock.listShipmentBuyers();
  }

  @Get('shipments')
  listShipments(@Req() request: AuthenticatedRequest) {
    return this.stock.listShipments(request.user.id);
  }

  @Post('shipments')
  @RequireStockPermission(['stock:operate', 'stock:shipment:manage'])
  createShipment(
    @Body() body: CreateStockShipmentDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.createShipment(body, request.user.id);
  }

  @Patch('shipments/:id/confirmation')
  @RequireStockPermission('stock:operate')
  confirmShipment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ConfirmStockShipmentDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.confirmShipment(id, body, request.user.id);
  }

  @Patch('shipments/:id/pricing')
  @RequireStockPermission('stock:shipment:price')
  updateShipmentPricing(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockShipmentPricingDto,
  ) {
    return this.stock.priceShipment(id, body);
  }

  @Patch('shipments/:id/ttn-details')
  @RequireStockPermission(['stock:operate', 'stock:shipment:manage'])
  updateShipmentTtnDetails(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateShipmentTtnDetailsDto,
  ) {
    return this.stock.updateShipmentTtnDetails(id, body);
  }

  @Patch('shipments/:id')
  @RequireStockPermission(['stock:operate', 'stock:shipment:manage'])
  updateShipment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreateStockShipmentDto,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.updateShipment(id, body, request.user.id);
  }

  @Delete('shipments/:id')
  @RequireStockPermission(['stock:operate', 'stock:shipment:manage'])
  removeShipment(
    @Param('id', ParseUUIDPipe) id: string,
    @Req() request: AuthenticatedRequest,
  ) {
    return this.stock.removeShipment(id, request.user.id);
  }
}
