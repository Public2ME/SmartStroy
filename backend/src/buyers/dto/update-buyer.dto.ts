import {
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  IsBoolean,
  MaxLength,
  MinLength,
  ValidateIf,
} from 'class-validator';

const buyerCountries = ['RB', 'RU'] as const;

export class UpdateBuyerDto {
  @IsOptional()
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  name?: string;

  @IsOptional()
  @IsString()
  @MaxLength(24)
  taxId?: string | null;

  @IsOptional()
  @IsIn(buyerCountries)
  registrationCountry?: (typeof buyerCountries)[number];

  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(400)
  address?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  contactPerson?: string | null;

  @IsOptional()
  @ValidateIf((_object, value: unknown) => value !== '')
  @IsEmail()
  @MaxLength(254)
  email?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  phone?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  bankName?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(34)
  bankAccount?: string | null;

  @IsOptional()
  @IsString()
  @MaxLength(20)
  bankBic?: string | null;
}
