import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { ReportLocationDto } from './dto/report-location.dto';
import { TrackingService } from './tracking.service';

@ApiTags('tracking')
@ApiBearerAuth()
@Controller('tracking')
export class TrackingController {
  constructor(private readonly tracking: TrackingService) {}

  // Seul un chauffeur peut publier une position. Un téléphone envoie un point toutes les 3 à 5 secondes (environ 20 par minute)
  @Roles('DRIVER')
  @Throttle({ default: { limit: 120, ttl: 60_000 } })
  @HttpCode(200)
  @Post('locations')
  report(@Body() dto: ReportLocationDto, @CurrentUser() user: AuthUser) {
    return this.tracking.report(dto, user.id);
  }

  @Get('buses')
  listLive() {
    return this.tracking.listLivePositions();
  }

  @Get('buses/:id/location')
  getBusLocation(@Param('id', ParseUUIDPipe) id: string) {
    return this.tracking.getBusLocation(id);
  }
}