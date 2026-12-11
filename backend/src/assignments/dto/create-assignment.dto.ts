import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsISO8601, IsOptional, IsUUID } from 'class-validator';

export class CreateAssignmentDto {
  @ApiProperty() @IsUUID()
  driverId!: string;

  @ApiProperty() @IsUUID()
  busId!: string;

  @ApiProperty({ example: '2026-12-02T06:00:00Z' }) @IsISO8601()
  startDate!: string;

  @ApiPropertyOptional({ description: 'Vide = affectation sans date de fin' }) @IsOptional() @IsISO8601()
  endDate?: string;
}