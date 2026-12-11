import { ApiProperty } from '@nestjs/swagger';
import { IsISO8601, IsUUID } from 'class-validator';

export class CreateTripDto {
  @ApiProperty() @IsUUID()
  routeId!: string;

  @ApiProperty() @IsUUID()
  busId!: string;

  @ApiProperty() @IsUUID()
  driverId!: string;

  @ApiProperty({ example: '2026-12-02T06:30:00Z', description: 'Heure de départ prévue, en UTC' }) @IsISO8601()
  scheduledStart!: string;
}