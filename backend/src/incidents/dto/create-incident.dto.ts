import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsNotEmpty, IsNumber, IsOptional, IsString, IsUUID, Max, MaxLength, Min } from 'class-validator';

export const INCIDENT_TYPES = ['BREAKDOWN', 'ACCIDENT', 'DELAY', 'TRAFFIC', 'OTHER'] as const;
export type IncidentTypeName = (typeof INCIDENT_TYPES)[number];

export class CreateIncidentDto {
  @ApiProperty({ enum: INCIDENT_TYPES }) @IsIn(INCIDENT_TYPES)
  type!: IncidentTypeName;

  @ApiProperty({ maxLength: 1000 }) @IsString() @IsNotEmpty() @MaxLength(1000)
  description!: string;

  @ApiPropertyOptional({ description: "Chauffeur : trajet concerné. Vide = trajet en cours. Ignoré pour un étudiant" })
  @IsOptional() @IsUUID()
  tripId?: string;

  @ApiPropertyOptional({ description: 'Étudiant : bus concerné. Ignoré pour un chauffeur (le bus est déduit du trajet)' })
  @IsOptional() @IsUUID()
  busId?: string;

  @ApiPropertyOptional({ description: 'Vide = dernière position connue du bus' })
  @IsOptional() @IsNumber() @Min(-90) @Max(90)
  latitude?: number;

  @ApiPropertyOptional() @IsOptional() @IsNumber() @Min(-180) @Max(180)
  longitude?: number;
}