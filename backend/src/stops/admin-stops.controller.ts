import { Body, Controller, Delete, HttpCode, Param, ParseUUIDPipe, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CreateStopDto } from './dto/create-stop.dto';
import { UpdateStopDto } from './dto/update-stop.dto';
import { StopsService } from './stops.service';

@ApiTags('admin/stops')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/stops')
export class AdminStopsController {
  constructor(private readonly stops: StopsService) {}

  @Post()
  create(@Body() dto: CreateStopDto, @CurrentUser() user: AuthUser) {
    return this.stops.create(dto, user.id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateStopDto, @CurrentUser() user: AuthUser) {
    return this.stops.update(id, dto, user.id);
  }

  @HttpCode(204)
  @Delete(':id')
  async remove(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    await this.stops.remove(id, user.id);
  }
}