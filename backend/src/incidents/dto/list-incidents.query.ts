import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsISO8601, IsOptional, IsUUID } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';
import { INCIDENT_TYPES } from './create-incident.dto';
import type { IncidentTypeName } from './create-incident.dto';

export const INCIDENT_STATUSES = ['NEW', 'IN_PROGRESS', 'RESOLVED'] as const;
export type IncidentStatusName = (typeof INCIDENT_STATUSES)[number];

export class ListIncidentsQuery extends PaginationQuery {
  @ApiPropertyOptional({ enum: INCIDENT_STATUSES }) @IsOptional() @IsIn(INCIDENT_STATUSES)
  status?: IncidentStatusName;

  @ApiPropertyOptional({ enum: INCIDENT_TYPES }) @IsOptional() @IsIn(INCIDENT_TYPES)
  type?: IncidentTypeName;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  busId?: string;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  tripId?: string;

  @ApiPropertyOptional({ description: 'À partir de cette date (UTC)' }) @IsOptional() @IsISO8601()
  from?: string;

  @ApiPropertyOptional({ description: "Jusqu'à cette date (UTC)" }) @IsOptional() @IsISO8601()
  to?: string;
}