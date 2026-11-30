import { ApiPropertyOptional } from '@nestjs/swagger';
import { IsOptional, IsUUID } from 'class-validator';

/** Un favori désigne soit une ligne, soit un arrêt, jamais les deux (vérifié dans le service). */
export class AddFavoriteDto {
  @ApiPropertyOptional({ description: 'Identifiant de la ligne (exclusif avec stopId)' })
  @IsOptional() @IsUUID()
  routeId?: string;

  @ApiPropertyOptional({ description: 'Identifiant de l’arrêt (exclusif avec routeId)' })
  @IsOptional() @IsUUID()
  stopId?: string;
}
