import {
  IsIn,
  IsObject,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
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
  @IsObject()
  attributes?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  attributeUnits?: Record<string, unknown>;
}
