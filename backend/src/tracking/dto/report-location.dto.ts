import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsISO8601, IsNumber, IsOptional, IsUUID, Max, Min } from 'class-validator';

export class ReportLocationDto {
  @ApiProperty() @IsUUID()
  tripId!: string;

  @ApiProperty({ example: 5.3097 }) @IsNumber() @Min(-90) @Max(90)
  latitude!: number;

  @ApiProperty({ example: -4.0127 }) @IsNumber() @Min(-180) @Max(180)
  longitude!: number;

  @ApiPropertyOptional({ description: 'Vitesse en km/h', example: 35.5 })
  @IsOptional() @IsNumber() @Min(0) @Max(300)
  speed?: number;

  @ApiPropertyOptional({ description: 'Direction en degrés (0 à 360)', example: 180 })
  @IsOptional() @IsNumber() @Min(0) @Max(360)
  heading?: number;

  @ApiPropertyOptional({ description: 'Précision en mètres', example: 8 })
  @IsOptional() @IsNumber() @Min(0) @Max(10000)
  accuracy?: number;

  @ApiProperty({ example: '2026-11-30T12:30:00Z', description: 'Date de la mesure, en UTC' })
  @IsISO8601()
  recordedAt!: string;
}