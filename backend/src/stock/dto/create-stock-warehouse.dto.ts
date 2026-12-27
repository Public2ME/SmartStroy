import { IsString, IsUUID, MaxLength, MinLength } from 'class-validator';

export class CreateStockWarehouseDto {
  @IsString()
  @MinLength(1)
  @MaxLength(40)
  number!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(300)
  address!: string;

  @IsUUID()
  storekeeperUserId!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(200)
  storekeeperName!: string;

  @IsString()
  @MinLength(1)
  @MaxLength(40)
  phone!: string;
}
