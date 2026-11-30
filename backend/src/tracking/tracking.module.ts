import { Module } from '@nestjs/common';
import { PositionStore } from './position-store.service';
import { TrackingController } from './tracking.controller';
import { TrackingService } from './tracking.service';

@Module({
  controllers: [TrackingController],
  providers: [TrackingService, PositionStore],
  exports: [TrackingService],
})
export class TrackingModule {}