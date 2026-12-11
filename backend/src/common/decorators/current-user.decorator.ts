import { createParamDecorator, ExecutionContext } from '@nestjs/common';
import { RoleName } from './roles.decorator';

export interface AuthUser {
  id: string;
  role: RoleName;
}

export const CurrentUser = createParamDecorator((_data: unknown, ctx: ExecutionContext): AuthUser => {
  return ctx.switchToHttp().getRequest().user;
});