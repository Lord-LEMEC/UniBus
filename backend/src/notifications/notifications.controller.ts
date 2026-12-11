import { Body, Controller, Delete, Get, HttpCode, HttpStatus, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CreateAnnouncementDto } from './dto/create-announcement.dto';
import { ListNotificationsQuery } from './dto/list-notifications.query';
import { RegisterDeviceDto } from './dto/register-device.dto';
import { NotificationsService } from './notifications.service';

@ApiTags('notifications')
@ApiBearerAuth()
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Post('devices')
  registerDevice(@Body() dto: RegisterDeviceDto, @CurrentUser() user: AuthUser) {
    return this.notifications.registerDevice(user.id, dto);
  }

  // Les jetons FCM ne contiennent que [A-Za-z0-9_:-] : ils passent tels quels dans l'URL
  @Delete('devices/:token')
  @HttpCode(HttpStatus.NO_CONTENT)
  unregisterDevice(@Param('token') token: string, @CurrentUser() user: AuthUser) {
    return this.notifications.unregisterDevice(user.id, token);
  }

  @Get()
  list(@Query() q: ListNotificationsQuery, @CurrentUser() user: AuthUser) {
    return this.notifications.list(user.id, q);
  }

  @Get('unread-count')
  unreadCount(@CurrentUser() user: AuthUser) {
    return this.notifications.unreadCount(user.id);
  }

  @Patch('read-all')
  markAllRead(@CurrentUser() user: AuthUser) {
    return this.notifications.markAllRead(user.id);
  }

  @Patch(':id/read')
  markRead(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.notifications.markRead(user.id, id);
  }

  @Roles('ADMIN')
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @Post('announcements')
  @HttpCode(HttpStatus.ACCEPTED)
  announce(@Body() dto: CreateAnnouncementDto, @CurrentUser() user: AuthUser) {
    return this.notifications.announce(dto, user.id);
  }
}
