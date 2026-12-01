import { Module } from '@nestjs/common';
import { AdminDriversController } from './admin-drivers.controller';
import { DriversService } from './drivers.service';

@Module({
  controllers: [AdminDriversController],
  providers: [DriversService],
})
export class DriversModule {}