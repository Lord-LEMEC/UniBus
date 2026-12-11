import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsString, MaxLength } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';

export class ListDriversQuery extends PaginationQuery {
  @ApiPropertyOptional({ description: 'Recherche dans le nom, l\'e-mail et le numéro de permis' })
  @IsOptional() @IsString() @MaxLength(100)
  search?: string;
}