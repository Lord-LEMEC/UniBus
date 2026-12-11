import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsISO8601, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';

export class ListAuditQuery extends PaginationQuery {
  @ApiPropertyOptional({ description: "Auteur de l'action" }) @IsOptional() @IsUUID()
  userId?: string;

  @ApiPropertyOptional({ description: 'Début du nom de l\'action, ex. TRIP_ ou USER_CREATED' })
  @IsOptional() @IsString() @MaxLength(50)
  action?: string;

  @ApiPropertyOptional({ description: 'À partir de cette date (UTC)' }) @IsOptional() @IsISO8601()
  from?: string;

  @ApiPropertyOptional({ description: "Jusqu'à cette date (UTC)" }) @IsOptional() @IsISO8601()
  to?: string;
}