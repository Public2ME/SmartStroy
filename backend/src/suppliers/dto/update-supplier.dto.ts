import {
  IsEmail,
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
  ValidateIf,
} from 'class-validator';

const supplierCountries = ['RB', 'RU'] as const;

export class UpdateSupplierDto {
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
  @IsIn(supplierCountries)
  registrationCountry?: (typeof supplierCountries)[number];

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
