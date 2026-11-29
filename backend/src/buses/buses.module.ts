import { Module } from '@nestjs/common';
import { AdminBusesController } from './admin-buses.controller';
import { BusesController } from './buses.controller';
import { BusesService } from './buses.service';

@Module({
  controllers: [BusesController, AdminBusesController],
  providers: [BusesService],
})
export class BusesModule {}