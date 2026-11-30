import { ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { ROUTE_STATUSES } from './create-route.dto';
import type { RouteStatusName } from './create-route.dto';

export class ListRoutesQuery {
  @ApiPropertyOptional({ default: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1)
  page: number = 1;

  @ApiPropertyOptional({ default: 20 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(100)
  limit: number = 20;

  @ApiPropertyOptional({ enum: ROUTE_STATUSES }) @IsOptional() @IsIn(ROUTE_STATUSES)
  status?: RouteStatusName;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(50)
  search?: string;
}