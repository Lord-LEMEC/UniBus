import { Controller, Get, Param, ParseUUIDPipe, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { ListStopsQuery } from './dto/list-stops.query';
import { StopsService } from './stops.service';

@ApiTags('stops')
@ApiBearerAuth()
@Controller('stops')
export class StopsController {
  constructor(private readonly stops: StopsService) {}

  @Get()
  findAll(@Query() q: ListStopsQuery) {
    return this.stops.findAll(q);
  }

  @Get(':id')
  findOne(@Param('id', ParseUUIDPipe) id: string) {
    return this.stops.findOne(id);
  }
}