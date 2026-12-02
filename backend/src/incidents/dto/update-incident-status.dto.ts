import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';

// On ne revient jamais à NEW : un incident rouvert repasse en IN_PROGRESS
export const NEXT_STATUSES = ['IN_PROGRESS', 'RESOLVED'] as const;
export type NextStatusName = (typeof NEXT_STATUSES)[number];

export class UpdateIncidentStatusDto {
  @ApiProperty({ enum: NEXT_STATUSES }) @IsIn(NEXT_STATUSES)
  status!: NextStatusName;
}