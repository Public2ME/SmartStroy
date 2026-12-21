import {
  IsArray,
  IsBoolean,
  IsNumber,
  IsOptional,
  IsString,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export class SalaryEmployeeDto {
  @IsString()
  @MaxLength(80)
  employeeId!: string;

  @IsString()
  @MaxLength(120)
  employeeName!: string;

  @IsNumber()
  @Min(0)
  base!: number;

  @IsNumber()
  @Min(0)
  rateCut!: number;

  @IsNumber()
  @Min(0)
  rateShip!: number;

  @IsNumber()
  @Min(0)
  bonus!: number;

  @IsNumber()
  @Min(0)
  deduct!: number;

  @IsNumber()
  @Min(0)
  advance!: number;

  @IsBoolean()
  paid!: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class SaveSalaryDto {
  @IsNumber()
  @Min(0)
  shipBase!: number;

  @IsNumber()
  @Min(0)
  cutBase!: number;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => SalaryEmployeeDto)
  employees!: SalaryEmployeeDto[];
}
