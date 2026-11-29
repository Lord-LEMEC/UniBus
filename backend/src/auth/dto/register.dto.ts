import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsEmail, IsNotEmpty, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';

export class RegisterDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  name: string;

  @ApiProperty() @IsEmail() @MaxLength(255)
  email: string;

  @ApiProperty({ minLength: 8 }) @IsString() @MinLength(8) @MaxLength(128)
  password: string;

  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(50)
  studentNumber: string;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(30)
  phone?: string;
}