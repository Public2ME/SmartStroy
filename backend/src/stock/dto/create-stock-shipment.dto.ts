import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsBoolean,
  IsArray,
  IsDateString,
  IsEnum,
  IsInt,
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

  @IsDateString()
  documentDate!: string;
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

export class UpdateShipmentTtnDetailsDto {
  @IsOptional()
  @IsString()
  @MaxLength(100)
  ttnNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  ttnShipperName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  ttnShipperTaxId?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  ttnShipperAddress?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  ttnPayerName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  ttnPayerAddress?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  ttnCarrierName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  ttnCarrierTaxId?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  ttnCarrierAddress?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  ttnLoadingPoint?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  ttnUnloadingPoint?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  vehicleNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  driverName?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  ttnTrailerNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  ttnTripSheetNumber?: string;

  @IsOptional()
  @IsString()
  @MaxLength(300)
  ttnBasis?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(1_000_000)
  ttnPackageCount?: number | null;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(1_000_000_000)
  ttnGrossWeight?: number | null;

  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @Max(1_000_000_000)
  ttnVatAmount?: number | null;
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
