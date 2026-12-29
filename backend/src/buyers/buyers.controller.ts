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
import {
  BuyerPermissionGuard,
  RequireBuyerPermission,
} from './buyer-permission.guard.js';
import { CreateBuyerDto } from './dto/create-buyer.dto.js';
import { UpdateBuyerDto } from './dto/update-buyer.dto.js';
import { BuyersService } from './buyers.service.js';

@Controller('buyers')
@UseGuards(JwtAuthGuard, BuyerPermissionGuard)
@RequireBuyerPermission('buyer:read')
export class BuyersController {
  constructor(private readonly buyers: BuyersService) {}

  @Get()
  list() {
    return this.buyers.list();
  }

  @Get('archive')
  listArchive() {
    return this.buyers.listArchive();
  }

  @Post()
  @RequireBuyerPermission('buyer:write')
  create(@Body() body: CreateBuyerDto) {
    return this.buyers.create(body);
  }

  @Patch(':id')
  @RequireBuyerPermission('buyer:write')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() body: UpdateBuyerDto) {
    return this.buyers.update(id, body);
  }

  @Delete(':id')
  @RequireBuyerPermission('buyer:write')
  remove(@Param('id', ParseUUIDPipe) id: string) {
    return this.buyers.remove(id);
  }

  @Post(':id/restore')
  @RequireBuyerPermission('buyer:write')
  restore(@Param('id', ParseUUIDPipe) id: string) {
    return this.buyers.restore(id);
  }
}
