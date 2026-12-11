import { Module } from '@nestjs/common';
import { AdminAssignmentsController } from './admin-assignments.controller';
import { AssignmentsService } from './assignments.service';

@Module({
  controllers: [AdminAssignmentsController],
  providers: [AssignmentsService],
})
export class AssignmentsModule {}