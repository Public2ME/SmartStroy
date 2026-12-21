import {
  IsDateString,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  MaxLength,
  Min,
} from 'class-validator';

export class MoveConsumableDto {
  @IsString()
  @IsIn(['oxygen', 'propane', 'inert', 'discs', 'electrodes'])
  itemKey!: string;

  @IsIn(['in', 'out'])
  type!: string;

  @IsNumber()
  @Min(0.01)
  qty!: number;

  @IsDateString()
  date!: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}
