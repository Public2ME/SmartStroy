import {
  Body,
  Controller,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { CreateIncomingDto } from './dto/create-incoming.dto.js';
import { CreateShipmentDto } from './dto/create-shipment.dto.js';
import { MoveConsumableDto } from './dto/move-consumable.dto.js';
import { SaveSalaryDto } from './dto/save-salary.dto.js';
import { UpdatePipeDto } from './dto/update-pipe.dto.js';
import { WarehouseService } from './warehouse.service.js';
import { WorkspaceAccessGuard } from './workspace-access.guard.js';

@Controller('warehouse')
@UseGuards(JwtAuthGuard, WorkspaceAccessGuard)
export class WarehouseController {
  constructor(private readonly warehouse: WarehouseService) {}

  @Get()
  snapshot(@Query('month') month = '2026-11') {
    return this.warehouse.snapshot(month);
  }

  @Post('incoming')
  receive(@Body() body: CreateIncomingDto) {
    return this.warehouse.receive(body);
  }

  @Post('shipments')
  ship(@Body() body: CreateShipmentDto) {
    return this.warehouse.ship(body);
  }

  @Patch('pipes/:id')
  changePipe(
    @Param('id', ParseIntPipe) id: number,
    @Body() body: UpdatePipeDto,
  ) {
    return this.warehouse.changePipe(id, body);
  }

  @Post('consumables/movements')
  moveConsumable(@Body() body: MoveConsumableDto) {
    return this.warehouse.moveConsumable(body);
  }

  @Put('salary/:month')
  saveSalary(@Param('month') month: string, @Body() body: SaveSalaryDto) {
    return this.warehouse.saveSalary(month, body);
  }
}
