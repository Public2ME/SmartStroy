import { IsOptional, IsString, MaxLength, MinLength } from 'class-validator';

export class UpdateMbpItemDto {
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name?: string;

  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(50)
  unit?: string;
}
