import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsEmail, IsIn, IsNotEmpty, IsOptional, IsString, MaxLength, MinLength, ValidateIf } from 'class-validator';

export const USER_ROLES = ['ADMIN', 'DRIVER', 'STUDENT'] as const;
export type UserRoleName = (typeof USER_ROLES)[number];
export const USER_STATUSES = ['ACTIVE', 'DISABLED'] as const;
export type UserStatusName = (typeof USER_STATUSES)[number];

export class CreateUserDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  name!: string;

  @ApiProperty() @IsEmail() @MaxLength(255)
  email!: string;

  @ApiProperty({ minLength: 8, description: "Mot de passe initial, que l'utilisateur doit changer" })
  @IsString() @MinLength(8) @MaxLength(128)
  password!: string;

  @ApiProperty({ enum: USER_ROLES }) @IsIn(USER_ROLES)
  role!: UserRoleName;

  @ApiPropertyOptional({ description: 'Obligatoire pour un chauffeur' })
  @ValidateIf((o: CreateUserDto) => o.role === 'DRIVER') @IsString() @IsNotEmpty() @MaxLength(50)
  licenseNumber?: string;

  @ApiPropertyOptional({ description: 'Obligatoire pour un étudiant' })
  @ValidateIf((o: CreateUserDto) => o.role === 'STUDENT') @IsString() @IsNotEmpty() @MaxLength(50)
  studentNumber?: string;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(30)
  phone?: string;
}