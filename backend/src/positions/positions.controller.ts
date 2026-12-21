import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { CreatePositionCategoryDto } from './dto/create-position-category.dto.js';
import { CreatePositionItemDto } from './dto/create-position-item.dto.js';
import { ListPositionItemsDto } from './dto/list-position-items.dto.js';
import { UpdatePositionItemDto } from './dto/update-position-item.dto.js';
import { UpdatePositionCategoryDto } from './dto/update-position-category.dto.js';
import {
  PositionPermissionGuard,
  RequirePositionPermission,
} from './position-permission.guard.js';
import { PositionsService } from './positions.service.js';

@Controller('position-categories')
@UseGuards(JwtAuthGuard, PositionPermissionGuard)
@RequirePositionPermission('position:read')
export class PositionsController {
  constructor(private readonly positions: PositionsService) {}

  @Get()
  list() {
    return this.positions.list();
  }

  @Get(':id/items')
  listItems(
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: ListPositionItemsDto,
  ) {
    return this.positions.listItems(id, query);
  }

  @Post(':id/items')
  @RequirePositionPermission('position:write')
  createItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CreatePositionItemDto,
  ) {
    return this.positions.createItem(id, body);
  }

  @Patch(':id/items/:itemId')
  @RequirePositionPermission('position:write')
  updateItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Param('itemId', ParseUUIDPipe) itemId: string,
    @Body() body: UpdatePositionItemDto,
  ) {
    return this.positions.updateItem(id, itemId, body);
  }

  @Delete(':id/items/:itemId')
  @RequirePositionPermission('position:write')
  removeItem(
    @Param('id', ParseUUIDPipe) id: string,
    @Param('itemId', ParseUUIDPipe) itemId: string,
  ) {
    return this.positions.removeItem(id, itemId);
  }

  @Post()
  @RequirePositionPermission('position:write')
  create(@Body() body: CreatePositionCategoryDto) {
    return this.positions.create(body);
  }

  @Patch(':id')
  @RequirePositionPermission('position:write')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdatePositionCategoryDto,
  ) {
    return this.positions.update(id, body);
  }

  @Delete(':id')
  @RequirePositionPermission('position:write')
  remove(@Param('id', ParseUUIDPipe) id: string) {
    return this.positions.remove(id);
  }
}
