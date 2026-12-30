import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsEnum,
  IsInt,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import {
  RetailConsumableMovementType,
  RetailPriceBasis,
  RetailStockStatus,
} from '../../generated/prisma/client.js';

export class RetailReceiptUnitDto {
  @IsString()
  @MinLength(1)
  @MaxLength(100)
  categoryName!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(200)
  itemName!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(100_000)
  lengthM!: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(100_000)
  diameterMm?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(10_000)
  wallMm?: number;

  @IsOptional()
  @IsObject()
  attributes?: Record<string, string>;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class CreateRetailReceiptDto {
  @IsDateString()
  receivedAt!: string;

  @IsString()
  @MaxLength(200)
  supplierName!: string;

  @IsString()
  @MaxLength(100)
  documentNumber!: string;

  @IsString()
  @MaxLength(500)
  note!: string;

  @IsString()
  @MinLength(1)
  warehouseId!: string;

  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(250)
  @ValidateNested({ each: true })
  @Type(() => RetailReceiptUnitDto)
  units!: RetailReceiptUnitDto[];
}

export class UpdateRetailUnitStatusDto {
  @IsEnum(RetailStockStatus)
  status!: RetailStockStatus;
}

export class CreateRetailShipmentDto {
  @IsDateString()
  shipmentDate!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(100_000)
  shippedLengthM!: number;

  @IsOptional()
  @IsEnum(RetailStockStatus)
  remnantStatus?: RetailStockStatus;

  @IsOptional()
  @IsEnum(RetailPriceBasis)
  priceBasis?: RetailPriceBasis;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  customerName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  customerType?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  ttnNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  eripNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  contractNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  powerOfAttorney?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  carrierName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  transportType?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  driverName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  vehicleNumber?: string;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  pricePerUnit?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  pipeCost?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  deliveryCost?: number;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  @Max(10_000)
  cutCount?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  cutCost?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0)
  oxygenQuantity?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  oxygenUnitPrice?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  oxygenCost?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0)
  propaneQuantity?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  propaneUnitPrice?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  propaneCost?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  baseCalculation?: number;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string;
}

export class CreateRetailConsumableMovementDto {
  @IsEnum(RetailConsumableMovementType)
  movementType!: RetailConsumableMovementType;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(1_000_000)
  quantity!: number;

  @IsDateString()
  movedAt!: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class UpdateRetailPayrollRecordDto {
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  base?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  cuttingRate?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  shipmentRate?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  bonus?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  extra?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  deduction?: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  advance?: number;

  @IsOptional()
  @IsBoolean()
  paid?: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string;
}

export class UpdateRetailPayrollBaseDto {
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  shipmentBase?: number | null;

  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0)
  cuttingBase?: number | null;
}
