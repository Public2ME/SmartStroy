import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsBoolean,
  IsArray,
  IsDateString,
  IsEnum,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';
import {
  StockShipmentCounterpartyType,
  StockShipmentDocumentType,
  StockShipmentPaymentMethod,
} from '../../generated/prisma/client.js';

export class CreateStockShipmentLineDto {
  @IsUUID()
  itemId!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(1_000_000_000)
  quantity!: number;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 4 })
  @Min(0)
  @Max(1_000_000_000)
  unitPrice?: number;
}

export class CreateStockShipmentDocumentDto {
  @IsEnum(StockShipmentDocumentType)
  type!: StockShipmentDocumentType;

  @IsString()
  @MinLength(1)
  @MaxLength(100)
  number!: string;

  @IsOptional()
  @IsDateString()
  documentDate?: string;
}

export class CreateStockShipmentDto {
  @IsDateString()
  shipmentDate!: string;

  @IsEnum(StockShipmentCounterpartyType)
  counterpartyType!: StockShipmentCounterpartyType;

  @IsUUID()
  buyerId!: string;

  @IsUUID()
  warehouseId!: string;

  @IsOptional()
  @IsEnum(StockShipmentPaymentMethod)
  paymentMethod?: StockShipmentPaymentMethod;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  vehicleNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  driverName?: string;

  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => CreateStockShipmentLineDto)
  lines!: CreateStockShipmentLineDto[];

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(30)
  @ValidateNested({ each: true })
  @Type(() => CreateStockShipmentDocumentDto)
  documents?: CreateStockShipmentDocumentDto[];
}

export class UpdateStockShipmentPricingLineDto {
  @IsUUID()
  id!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 4 })
  @Min(0)
  @Max(1_000_000_000)
  unitPrice!: number;
}

export class UpdateStockShipmentPricingDto {
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => UpdateStockShipmentPricingLineDto)
  lines!: UpdateStockShipmentPricingLineDto[];
}

export enum StockShipmentConfirmationAction {
  SHIP = 'SHIP',
  REQUEST_CORRECTION = 'REQUEST_CORRECTION',
}

export class ConfirmStockShipmentLineDto {
  @IsUUID()
  id!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0)
  @Max(1_000_000_000)
  actualQuantity!: number;

  @IsBoolean()
  checked!: boolean;
}

export class ConfirmStockShipmentDto {
  @IsEnum(StockShipmentConfirmationAction)
  action!: StockShipmentConfirmationAction;

  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => ConfirmStockShipmentLineDto)
  lines!: ConfirmStockShipmentLineDto[];
}
