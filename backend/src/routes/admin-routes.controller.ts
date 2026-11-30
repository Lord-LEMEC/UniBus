import { Body, Controller, Delete, Param, ParseUUIDPipe, Patch, Post, Put } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CreateRouteDto } from './dto/create-route.dto';
import { SetRouteStopsDto } from './dto/set-route-stops.dto';
import { UpdateRouteDto } from './dto/update-route.dto';
import { RoutesService } from './routes.service';

@ApiTags('admin/routes')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/routes')
export class AdminRoutesController {
  constructor(private readonly routes: RoutesService) {}

  @Post()
  create(@Body() dto: CreateRouteDto, @CurrentUser() user: AuthUser) {
    return this.routes.create(dto, user.id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateRouteDto, @CurrentUser() user: AuthUser) {
    return this.routes.update(id, dto, user.id);
  }

  // Désactive la ligne (statut INACTIVE), ne la supprime pas
  @Delete(':id')
  disable(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.routes.disable(id, user.id);
  }

  @Put(':id/stops')
  setStops(@Param('id', ParseUUIDPipe) id: string, @Body() dto: SetRouteStopsDto, @CurrentUser() user: AuthUser) {
    return this.routes.setStops(id, dto.stopIds, user.id);
  }
}