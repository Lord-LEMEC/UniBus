import { ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsBoolean, IsOptional, IsUUID } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';

export class ListAssignmentsQuery extends PaginationQuery {
  @ApiPropertyOptional() @IsOptional() @IsUUID()
  driverId?: string;

  @ApiPropertyOptional() @IsOptional() @IsUUID()
  busId?: string;

  @ApiPropertyOptional({ description: 'true : uniquement les affectations en cours' })
  @IsOptional() @Transform(({ value }) => value === 'true' || value === true) @IsBoolean()
  current?: boolean;
}