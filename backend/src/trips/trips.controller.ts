import { Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { HistoryQuery } from './dto/history.query';
import { TripsService } from './trips.service';

@ApiTags('trips')
@ApiBearerAuth()
@Controller('trips')
export class TripsController {
  constructor(private readonly trips: TripsService) {}

  // "active" et "mine" doivent rester AVANT les routes en ":id"
  @Get('active')
  findActive() {
    return this.trips.findActive();
  }

  @Roles('DRIVER')
  @Get('mine')
  findMine(@CurrentUser() user: AuthUser) {
    return this.trips.findMine(user.id);
  }

  @Roles('ADMIN', 'DRIVER')
  @Get(':id/history')
  history(@Param('id', ParseUUIDPipe) id: string, @Query() q: HistoryQuery, @CurrentUser() user: AuthUser) {
    return this.trips.history(id, q, user);
  }

  @Roles('DRIVER')
  @HttpCode(200)
  @Post(':id/start')
  start(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.trips.start(id, user.id);
  }

  @Roles('DRIVER')
  @HttpCode(200)
  @Post(':id/pause')
  pause(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.trips.pause(id, user.id);
  }

  @Roles('DRIVER')
  @HttpCode(200)
  @Post(':id/resume')
  resume(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.trips.resume(id, user.id);
  }

  @Roles('DRIVER')
  @HttpCode(200)
  @Post(':id/end')
  end(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.trips.end(id, user.id);
  }
}