import { Body, Controller, Get, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AssignmentsService } from './assignments.service';
import { CreateAssignmentDto } from './dto/create-assignment.dto';
import { ListAssignmentsQuery } from './dto/list-assignments.query';
import { UpdateAssignmentDto } from './dto/update-assignment.dto';

@ApiTags('admin/assignments')
@ApiBearerAuth()
@Roles('ADMIN')
@Controller('admin/assignments')
export class AdminAssignmentsController {
  constructor(private readonly assignments: AssignmentsService) {}

  @Get()
  findAll(@Query() q: ListAssignmentsQuery) {
    return this.assignments.findAll(q);
  }

  @Post()
  create(@Body() dto: CreateAssignmentDto, @CurrentUser() user: AuthUser) {
    return this.assignments.create(dto, user.id);
  }

  @Patch(':id')
  update(@Param('id', ParseUUIDPipe) id: string, @Body() dto: UpdateAssignmentDto, @CurrentUser() user: AuthUser) {
    return this.assignments.update(id, dto, user.id);
  }
}