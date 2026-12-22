import { IsString, MaxLength, MinLength } from 'class-validator';

export class CreateStockCategoryDto {
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name!: string;

  @IsString()
  @MaxLength(1000)
  description!: string;
}
