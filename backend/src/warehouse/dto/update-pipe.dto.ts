import {
  IsDateString,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  MaxLength,
  Max,
  Min,
} from 'class-validator';

export class UpdatePipeDto {
  @IsOptional()
  @IsNumber()
  @Min(20)
  @Max(2500)
  diam?: number;

  @IsOptional()
  @IsNumber()
  @Min(1)
  @Max(100)
  wall?: number;

  @IsOptional()
  @IsNumber()
  @Min(0.01)
  length?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  expense?: number;

  @IsOptional()
  @IsIn(['WHOLE', 'PIECE', 'REMNANT', 'SCRAP', 'SHIPPED'])
  status?: string;

  @IsOptional()
  @IsDateString()
  ship_date?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  client?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  ttn?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  contract?: string;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  poa?: string;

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
  @MaxLength(40)
  client_type?: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  transport_type?: string;

  @IsOptional()
  @IsNumber()
  @Min(0)
  cuts?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  oxygen?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  propane?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  delivery?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  pipe_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  oxygen_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  propane_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  cut_cost?: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  base_calc?: number;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  note?: string;
}
