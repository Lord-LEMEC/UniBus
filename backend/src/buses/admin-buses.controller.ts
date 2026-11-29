import { Body, Controller, Delete, Param, ParseUUIDPipe, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { BusesService } from './buses.service';
import { CreateBusDto } from './dto/create-bus.dto';
import { UpdateBusDto } from './dto/update-bus.dto';

@ApiTags('admin/buses')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/buses')
export class AdminBusesController {
  constructor(private readonly buses: BusesService) {}

  @Post()
  create(@Body() dto: CreateBusDto, @CurrentUser() user: AuthUser) {
    return this.buses.create(dto, user.id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateBusDto, @CurrentUser() user: AuthUser) {
    return this.buses.update(id, dto, user.id);
  }

  // Désactive le bus (statut INACTIVE), ne le supprime pas
  @Delete(':id')
  disable(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.buses.disable(id, user.id);
  }
}