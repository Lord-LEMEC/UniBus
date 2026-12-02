import { Module } from '@nestjs/common';
import { TrackingModule } from '../tracking/tracking.module';
import { IncidentsController } from './incidents.controller';
import { IncidentsService } from './incidents.service';

@Module({
  imports: [TrackingModule],
  controllers: [IncidentsController],
  providers: [IncidentsService],
})
export class IncidentsModule {}