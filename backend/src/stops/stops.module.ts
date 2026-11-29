import { Module } from '@nestjs/common';
import { AdminStopsController } from './admin-stops.controller';
import { StopsController } from './stops.controller';
import { StopsService } from './stops.service';

@Module({
  controllers: [StopsController, AdminStopsController],
  providers: [StopsService],
})
export class StopsModule {}