import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsOptional, IsString, MaxLength } from 'class-validator';

export const ROUTE_STATUSES = ['ACTIVE', 'INACTIVE'] as const;
export type RouteStatusName = (typeof ROUTE_STATUSES)[number];

export class CreateRouteDto {
  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  name!: string;

  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  startPoint!: string;

  @ApiProperty() @IsString() @IsNotEmpty() @MaxLength(100)
  endPoint!: string;

  @ApiPropertyOptional({ enum: ROUTE_STATUSES }) @IsOptional() @IsIn(ROUTE_STATUSES)
  status?: RouteStatusName;
}