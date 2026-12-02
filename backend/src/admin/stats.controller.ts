import { Controller, Get } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Roles } from '../common/decorators/roles.decorator';
import { StatsService } from './stats.service';

@ApiTags('admin/stats')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/stats')
export class StatsController {
  constructor(private readonly stats: StatsService) {}

  @Get()
  getStats() {
    return this.stats.getStats();
  }
}