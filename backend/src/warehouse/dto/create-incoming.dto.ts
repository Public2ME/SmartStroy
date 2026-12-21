import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsDateString,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class CreateIncomingDto {
  @IsDateString()
  date!: string;

  @IsString()
  @MaxLength(200)
  supplier!: string;

  @IsString()
  @MaxLength(200)
  doc!: string;

  @IsNumber()
  @Min(20)
  @Max(2500)
  diam!: number;

  @IsNumber()
  @Min(1)
  @Max(100)
  wall!: number;

  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(200)
  @IsNumber({}, { each: true })
  @Min(0.01, { each: true })
  lengths!: number[];

  @IsOptional()
  @IsNumber()
  @Min(0)
  pricePerTon?: number;

  @IsOptional()
  @IsIn(['AUTO', 'WHOLE', 'PIECE', 'REMNANT', 'SCRAP'])
  status?: string;
}
