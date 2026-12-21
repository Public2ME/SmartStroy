import {
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';
import { positionCategoryIconKeys } from './create-position-category.dto.js';

export class UpdatePositionCategoryDto {
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  description?: string;

  @IsOptional()
  @IsIn(positionCategoryIconKeys)
  iconKey?: (typeof positionCategoryIconKeys)[number];
}
