import { Module } from '@nestjs/common';
import { TrackingModule } from '../tracking/tracking.module';
import { AdminTripsController } from './admin-trips.controller';
import { AdminTripsService } from './admin-trips.service';
import { TripsController } from './trips.controller';
import { TripsService } from './trips.service';

@Module({
  imports: [TrackingModule],
  controllers: [TripsController, AdminTripsController],
  providers: [TripsService, AdminTripsService],
})
export class TripsModule {}