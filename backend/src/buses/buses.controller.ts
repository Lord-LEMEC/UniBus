import { Controller, Get, Param, ParseUUIDPipe, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { BusesService } from './buses.service';
import { ListBusesQuery } from './dto/list-buses.query';

@ApiTags('buses')
@ApiBearerAuth()
@Controller('buses')
export class BusesController {
  constructor(private readonly buses: BusesService) {}

  @Get()
  findAll(@Query() q: ListBusesQuery) {
    return this.buses.findAll(q);
  }

  // Doit rester AVANT ':id', sinon "active" serait lu comme un identifiant
  @Get('active')
  findActive() {
    return this.buses.findActive();
  }

  @Get(':id')
  findOne(@Param('id', ParseUUIDPipe) id: string) {
    return this.buses.findOne(id);
  }
}