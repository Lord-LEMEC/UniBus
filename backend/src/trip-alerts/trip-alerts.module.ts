import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { TrackingModule } from '../tracking/tracking.module';
import { TripAlertsService } from './trip-alerts.service';

@Module({
  imports: [TrackingModule, NotificationsModule],
  providers: [TripAlertsService],
})
export class TripAlertsModule {}
