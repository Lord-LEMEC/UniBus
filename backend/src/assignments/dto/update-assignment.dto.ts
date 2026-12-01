import { ApiProperty } from '@nestjs/swagger';
import { IsISO8601 } from 'class-validator';

export class UpdateAssignmentDto {
  @ApiProperty({ description: 'Nouvelle date de fin' }) @IsISO8601()
  endDate!: string;
}