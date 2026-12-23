import { Type } from 'class-transformer';
import {
  IsIn,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateIf,
} from 'class-validator';
import { stockUnits } from './create-stock-receipt.dto.js';

export class CreateStockItemDto {
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name!: string;

  @IsIn(stockUnits)
  unit!: (typeof stockUnits)[number];

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0)
  @Max(1_000_000_000)
  quantity?: number;

  @ValidateIf((input: CreateStockItemDto) => (input.quantity ?? 0) > 0)
  @IsUUID()
  initialWarehouseId?: string;

  @IsOptional()
  @IsObject()
  attributes?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  attributeUnits?: Record<string, unknown>;
}
