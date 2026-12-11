import { ApiProperty } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsString, MaxLength } from 'class-validator';

export const ANNOUNCEMENT_AUDIENCES = ['STUDENT', 'DRIVER', 'ALL'] as const;
export type AnnouncementAudience = (typeof ANNOUNCEMENT_AUDIENCES)[number];

export class CreateAnnouncementDto {
  @ApiProperty({ maxLength: 100 }) @IsString() @IsNotEmpty() @MaxLength(100)
  title!: string;

  @ApiProperty({ maxLength: 500 }) @IsString() @IsNotEmpty() @MaxLength(500)
  message!: string;

  @ApiProperty({ enum: ANNOUNCEMENT_AUDIENCES, description: 'Destinataires : étudiants, chauffeurs ou tous' })
  @IsIn(ANNOUNCEMENT_AUDIENCES)
  audience!: AnnouncementAudience;
}
