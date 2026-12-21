import { IsIn, IsString, MaxLength, MinLength } from 'class-validator';

export const positionCategoryIconKeys = [
  'category',
  'materials',
  'shield',
  'construction',
  'train',
  'beam',
  'components',
  'factory',
  'water',
  'recycling',
  'foundation',
  'support',
  'horizontalRule',
] as const;

export class CreatePositionCategoryDto {
  @IsString()
  @MinLength(1)
  @MaxLength(120)
  name!: string;

  @IsString()
  @MaxLength(1000)
  description!: string;

  @IsIn(positionCategoryIconKeys)
  iconKey!: (typeof positionCategoryIconKeys)[number];
}
