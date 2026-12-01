import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsISO8601, IsOptional, IsUUID } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';

export const TRIP_STATUSES = ['SCHEDULED', 'ACTIVE', 'PAUSED', 'COMPLETED', 'CANCELLED'] as const;
export type TripStatusFilter = (typeof TRIP_STATUSES)[number];

export class ListTripsQuery extends PaginationQuery {
  @ApiPropertyOptional({ enum: TRIP_STATUSES }) @IsOptional() @IsIn(TRIP_STATUSES)
  status?: TripStatusFilter;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  driverId?: string;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  busId?: string;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  routeId?: string;

  @ApiPropertyOptional({ description: 'Départ prévu à partir de cette date (UTC)' }) @IsOptional() @IsISO8601()
  from?: string;

  @ApiPropertyOptional({ description: "Départ prévu jusqu'à cette date (UTC)" }) @IsOptional() @IsISO8601()
  to?: string;
}