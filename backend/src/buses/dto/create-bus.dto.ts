import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsInt, IsNotEmpty, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';

export const BUS_STATUSES = ['ACTIVE', 'INACTIVE', 'MAINTENANCE'] as const;
export type BusStatusName = (typeof BUS_STATUSES)[number];

export class CreateBusDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(30)
  registrationNumber!: string;

  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(30)
  busNumber!: string;

  @ApiProperty({ minimum: 1, maximum: 200 }) @IsInt() @Min(1) @Max(200)
  capacity!: number;

  @ApiPropertyOptional({ enum: BUS_STATUSES }) @IsOptional() @IsIn(BUS_STATUSES)
  status?: BusStatusName;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(500)
  description?: string;
}