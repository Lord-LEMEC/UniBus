import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { PositionStore } from './position-store.service';
import { TrackingController } from './tracking.controller';
import { TrackingGateway } from './tracking.gateway';
import { TrackingService } from './tracking.service';

@Module({
  imports: [JwtModule.register({})],
  controllers: [TrackingController],
  providers: [TrackingService, PositionStore, TrackingGateway],
  exports: [TrackingService, PositionStore],
})
export class TrackingModule {}