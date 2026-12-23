import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayNotEmpty,
  IsArray,
  IsDateString,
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
  ValidateNested,
} from 'class-validator';

export const stockUnits = [
  'шт.',
  'м',
  'м.п.',
  'кг',
  'т',
  'л',
  'м²',
  'м³',
  'компл.',
  'упак.',
  'мешок',
  'лист',
  'рул.',
  'пара',
] as const;

export class StockReceiptLineDto {
  @IsUUID()
  categoryId!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name!: string;

  @IsIn(stockUnits)
  unit!: (typeof stockUnits)[number];

  @Type(() => Number)
  @IsNumber()
  @Min(0.001)
  @Max(1000000000)
  quantity!: number;

  @IsOptional()
  @IsObject()
  attributes?: Record<string, unknown>;

  @IsOptional()
  @IsObject()
  attributeUnits?: Record<string, unknown>;
}

export class CreateStockReceiptDto {
  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @IsUUID()
  categoryId?: string;

  @ValidateIf((input: CreateStockReceiptDto) => input.items !== undefined)
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => StockReceiptLineDto)
  items?: StockReceiptLineDto[];

  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name?: string;

  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @IsIn(stockUnits)
  unit?: (typeof stockUnits)[number];

  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @Type(() => Number)
  @IsNumber()
  @Min(0.001)
  @Max(1000000000)
  quantity?: number;

  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @IsOptional()
  @IsObject()
  attributes?: Record<string, unknown>;

  @ValidateIf((input: CreateStockReceiptDto) => input.items === undefined)
  @IsOptional()
  @IsObject()
  attributeUnits?: Record<string, unknown>;

  @IsUUID()
  supplierId!: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  contractNumber?: string;

  @IsDateString()
  deliveryDate!: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  vehicleNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  driverName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  ttnCmr?: string;

  @IsUUID()
  warehouseId!: string;
}
