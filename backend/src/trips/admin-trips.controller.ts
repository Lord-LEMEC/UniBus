import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AdminTripsService } from './admin-trips.service';
import { CreateTripDto } from './dto/create-trip.dto';
import { ListTripsQuery } from './dto/list-trips.query';
import { UpdateTripDto } from './dto/update-trip.dto';

@ApiTags('admin/trips')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/trips')
export class AdminTripsController {
  constructor(private readonly trips: AdminTripsService) {}

  @Get()
  findAll(@Query() q: ListTripsQuery) {
    return this.trips.findAll(q);
  }

  @Get(':id')
  findOne(@Param('id', ParseUUIDPipe) id: string) {
    return this.trips.findOne(id);
  }

  @Post()
  create(@Body() dto: CreateTripDto, @CurrentUser() user: AuthUser) {
    return this.trips.create(dto, user.id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateTripDto, @CurrentUser() user: AuthUser) {
    return this.trips.update(id, dto, user.id);
  }

  @HttpCode(200)
  @Post(':id/cancel')
  cancel(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.trips.cancel(id, user.id);
  }
}