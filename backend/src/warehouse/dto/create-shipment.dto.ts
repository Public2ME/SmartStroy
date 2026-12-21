import {
  IsDateString,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  MaxLength,
  Min,
} from 'class-validator';

export class CreateShipmentDto {
  @IsInt()
  @Min(1)
  pipeId!: number;

  @IsNumber()
  @Min(0.01)
  shippedLen!: number;

  @IsDateString()
  ship_date!: string;

  @IsOptional()
  @IsIn(['PIECE', 'REMNANT', 'SCRAP'])
  remnantStatus?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  cuts?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  cut_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  oxygen?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  oxygenPrice?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  oxygen_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  propane?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  propanePrice?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  propane_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  pipe_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  delivery?: number;

  @IsString()
  @MaxLength(200)
  client!: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  client_type?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  transport_type?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  driver?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  carrier?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  vehicle?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  poa?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  ttn?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  contract?: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  base_calc?: number;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string;
}
