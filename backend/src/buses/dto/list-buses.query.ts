import { ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsIn, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { BUS_STATUSES } from './create-bus.dto';
import type { BusStatusName } from './create-bus.dto';

export class ListBusesQuery {
  @ApiPropertyOptional({ default: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1)
  page: number = 1;

  @ApiPropertyOptional({ default: 20 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(100)
  limit: number = 20;

  @ApiPropertyOptional({ enum: BUS_STATUSES }) @IsOptional() @IsIn(BUS_STATUSES)
  status?: BusStatusName;

  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(50)
  search?: string;
}