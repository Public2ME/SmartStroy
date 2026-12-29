import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { CreateSupplierDto } from './dto/create-supplier.dto.js';
import { UpdateSupplierDto } from './dto/update-supplier.dto.js';
import {
  RequireSupplierPermission,
  SupplierPermissionGuard,
} from './supplier-permission.guard.js';
import { SuppliersService } from './suppliers.service.js';

@Controller('suppliers')
@UseGuards(JwtAuthGuard, SupplierPermissionGuard)
@RequireSupplierPermission('supplier:read')
export class SuppliersController {
  constructor(private readonly suppliers: SuppliersService) {}

  @Get()
  list() {
    return this.suppliers.list();
  }

  @Get('archive')
  listArchive() {
    return this.suppliers.listArchive();
  }

  @Post()
  @RequireSupplierPermission('supplier:write')
  create(@Body() body: CreateSupplierDto) {
    return this.suppliers.create(body);
  }

  @Patch(':id')
  @RequireSupplierPermission('supplier:write')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateSupplierDto,
  ) {
    return this.suppliers.update(id, body);
  }

  @Delete(':id')
  @RequireSupplierPermission('supplier:write')
  remove(@Param('id', ParseUUIDPipe) id: string) {
    return this.suppliers.remove(id);
  }

  @Post(':id/restore')
  @RequireSupplierPermission('supplier:write')
  restore(@Param('id', ParseUUIDPipe) id: string) {
    return this.suppliers.restore(id);
  }
}
