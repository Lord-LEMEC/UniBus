import { Body, Controller, Get, Param, ParseUUIDPipe, Patch, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { DriversService } from './drivers.service';
import { ListDriversQuery } from './dto/list-drivers.query';
import { UpdateDriverDto } from './dto/update-driver.dto';

@ApiTags('admin/drivers')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/drivers')
export class AdminDriversController {
  constructor(private readonly drivers: DriversService) {}

  @Get()
  findAll(@Query() q: ListDriversQuery) {
    return this.drivers.findAll(q);
  }

  @Get(':id')
  findOne(@Param('id', ParseUUIDPipe) id: string) {
    return this.drivers.findOne(id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateDriverDto, @CurrentUser() user: AuthUser) {
    return this.drivers.update(id, dto, user.id);
  }
}