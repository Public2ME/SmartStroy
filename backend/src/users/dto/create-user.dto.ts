import { IsEmail, IsIn, IsString, MaxLength, MinLength } from 'class-validator';

export const assignableRoleCodes = [
  'SITE_MANAGER',
  'PROCUREMENT',
  'APPROVER',
  'ACCOUNTANT',
  'STOREKEEPER',
  'DRIVER',
  'WORKER',
  'SUPPLIER',
  'BUYER',
] as const;

export class CreateUserDto {
  @IsEmail()
  @MaxLength(254)
  email!: string;

  @IsString()
  @MinLength(2)
  @MaxLength(120)
  fullName!: string;

  @IsString()
  @MinLength(12)
  @MaxLength(128)
  password!: string;

  @IsIn(assignableRoleCodes)
  roleCode!: (typeof assignableRoleCodes)[number];
}
