import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsNotEmpty, IsNumber, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';

export class CreateStopDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  name!: string;

  @ApiProperty({ example: 5.36 }) @IsNumber() @Min(-90) @Max(90)
  latitude!: number;

  @ApiProperty({ example: -3.987 }) @IsNumber() @Min(-180) @Max(180)
  longitude!: number;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(500)
  description?: string;
}