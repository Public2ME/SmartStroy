import {
  IsIn,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';

const moneyPattern = /^\d{1,12}(?:\.\d{1,2})?$/;

export class PositionItemPriceDto {
  @IsOptional()
  @IsString()
  @MaxLength(30)
  unit?: string;

  @IsIn(['BYN', 'RUB'])
  currency!: 'BYN' | 'RUB';

  @IsString()
  @Matches(moneyPattern)
  amount!: string;

  @IsOptional()
  @IsString()
  @Matches(moneyPattern)
  amountWithVat?: string | null;

  @IsOptional()
  @IsString()
  @Matches(moneyPattern)
  amountWithoutVat?: string | null;

  @IsOptional()
  @IsString()
  @Matches(moneyPattern)
  minAmount?: string | null;

  @IsOptional()
  @IsString()
  @Matches(moneyPattern)
  maxAmount?: string | null;
}
