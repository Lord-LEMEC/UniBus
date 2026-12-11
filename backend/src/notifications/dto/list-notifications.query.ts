import { ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsBoolean, IsOptional } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';

export class ListNotificationsQuery extends PaginationQuery {
  @ApiPropertyOptional({ description: 'Uniquement les notifications non lues' })
  @IsOptional() @Transform(({ value }) => value === 'true' || value === true) @IsBoolean()
  unreadOnly?: boolean;
}
