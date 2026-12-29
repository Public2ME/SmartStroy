import {
  ArrayMaxSize,
  ArrayNotEmpty,
  ArrayUnique,
  IsArray,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export class CreateMbpIssueDto {
  @IsUUID()
  itemId!: string;

  @IsUUID()
  employeeUserId!: string;

  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 3 })
  @Min(0.001)
  @Max(1_000_000_000)
  quantity!: number;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  reason?: string;
}

export class CreateMbpIssueBatchDto {
  @IsArray()
  @ArrayNotEmpty()
  @ArrayMaxSize(100)
  @ArrayUnique((line: CreateMbpIssueDto) => line.itemId)
  @ValidateNested({ each: true })
  @Type(() => CreateMbpIssueDto)
  items!: CreateMbpIssueDto[];
}
