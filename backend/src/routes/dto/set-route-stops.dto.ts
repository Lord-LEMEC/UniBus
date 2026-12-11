import { ApiProperty } from '@nestjs/swagger';
import { ArrayMaxSize, ArrayMinSize, ArrayUnique, IsArray, IsUUID } from 'class-validator';

export class SetRouteStopsDto {
  @ApiProperty({ type: [String], description: "Identifiants des arrêts, dans l'ordre de passage" })
  @IsArray() @ArrayMinSize(2) @ArrayMaxSize(100) @ArrayUnique() @IsUUID(undefined, { each: true })
  stopIds!: string[];
}