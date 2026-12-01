import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { PaginationQuery } from '../../common/dto/pagination.query';
import { USER_ROLES, USER_STATUSES } from './create-user.dto';
import type { UserRoleName, UserStatusName } from './create-user.dto';

export class ListUsersQuery extends PaginationQuery {
  @ApiPropertyOptional({ enum: USER_ROLES }) @IsOptional() @IsIn(USER_ROLES)
  role?: UserRoleName;

  @ApiPropertyOptional({ enum: USER_STATUSES }) @IsOptional() @IsIn(USER_STATUSES)
  status?: UserStatusName;

  @ApiPropertyOptional({ description: 'Recherche dans le nom et l\'e-mail' }) @IsOptional() @IsString() @MaxLength(100)
  search?: string;
}