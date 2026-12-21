import {
  IsEmail,
  IsIn,
  IsString,
  MaxLength,
  MinLength,
  ValidateIf,
} from 'class-validator';

export class RegisterDto {
  @IsIn(['INDIVIDUAL', 'LEGAL_ENTITY'])
  accountType!: 'INDIVIDUAL' | 'LEGAL_ENTITY';

  @IsEmail()
  @MaxLength(254)
  email!: string;

  @IsString()
  @MinLength(2)
  @MaxLength(120)
  fullName!: string;

  @IsString()
  @MinLength(7)
  @MaxLength(32)
  phone!: string;

  @IsString()
  @MinLength(12)
  @MaxLength(128)
  password!: string;

  @ValidateIf((registration) => registration.accountType === 'LEGAL_ENTITY')
  @IsString()
  @MinLength(2)
  @MaxLength(160)
  companyName?: string;

  @ValidateIf((registration) => registration.accountType === 'LEGAL_ENTITY')
  @IsString()
  @MinLength(3)
  @MaxLength(32)
  taxId?: string;

  @ValidateIf((registration) => registration.accountType === 'LEGAL_ENTITY')
  @IsIn(['RB', 'RU'])
  registrationCountry?: 'RB' | 'RU';
}
