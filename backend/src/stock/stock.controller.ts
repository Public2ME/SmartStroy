import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { CreateStockCategoryDto } from './dto/create-stock-category.dto.js';
import { CreateStockItemDto } from './dto/create-stock-item.dto.js';
import { CreateStockIssueDto } from './dto/create-stock-issue.dto.js';
import { CreateStockShipmentDto } from './dto/create-stock-shipment.dto.js';
import { CreateStockReceiptDto } from './dto/create-stock-receipt.dto.js';
import { CreateStockWarehouseDto } from './dto/create-stock-warehouse.dto.js';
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
  listItems(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.listItems(id);
  }

  @Post('categories/:id/items')
  @RequireStockPermission('stock:write')
  createItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreateStockItemDto,
  ) {
    return this.stock.createItem(id, body);
  }

  @Patch('items/:id')
  @RequireStockPermission('stock:write')
  updateItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockItemDto,
  ) {
    return this.stock.updateItem(id, body);
  }

  @Delete('items/:id')
  @RequireStockPermission('stock:write')
  removeItem(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeItem(id);
  }

  @Get('suppliers')
  listSuppliers() {
    return this.stock.listSuppliers();
  }

  @Get('warehouses')
  listWarehouses() {
    return this.stock.listWarehouses();
  }

  @Post('warehouses')
  @RequireStockPermission('stock:write')
  createWarehouse(@Body() body: CreateStockWarehouseDto) {
    return this.stock.createWarehouse(body);
  }

  @Patch('warehouses/:id')
  @RequireStockPermission('stock:write')
  updateWarehouse(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateStockWarehouseDto,
  ) {
    return this.stock.updateWarehouse(id, body);
  }

  @Delete('warehouses/:id')
  @RequireStockPermission('stock:write')
  removeWarehouse(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeWarehouse(id);
  }

  @Post('receipts')
  @RequireStockPermission('stock:write')
  receive(@Body() body: CreateStockReceiptDto) {
    return this.stock.receive(body);
  }

  @Post('issues')
  @RequireStockPermission('stock:write')
  issue(@Body() body: CreateStockIssueDto) {
    return this.stock.issue(body);
  }

  @Get('shipment-items')
  listShipmentItems() {
    return this.stock.listShipmentItems();
  }

  @Get('shipments')
  listShipments() {
    return this.stock.listShipments();
  }

  @Post('shipments')
  @RequireStockPermission('stock:write')
  createShipment(@Body() body: CreateStockShipmentDto) {
    return this.stock.createShipment(body);
  }

  @Patch('shipments/:id')
  @RequireStockPermission('stock:write')
  updateShipment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreateStockShipmentDto,
  ) {
    return this.stock.updateShipment(id, body);
  }

  @Delete('shipments/:id')
  @RequireStockPermission('stock:write')
  removeShipment(@Param('id', ParseUUIDPipe) id: string) {
    return this.stock.removeShipment(id);
  }
}
