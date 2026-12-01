import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import * as argon2 from 'argon2';
import { PrismaService } from '../prisma/prisma.service';
import { CreateUserDto } from './dto/create-user.dto';
import { ListUsersQuery } from './dto/list-users.query';
import { UpdateUserDto } from './dto/update-user.dto';

// Jamais de passwordHash dans les réponses
const USER_SELECT = {
  id: true,
  name: true,
  email: true,
  role: true,
  status: true,
  createdAt: true,
  student: { select: { id: true, studentNumber: true, phone: true } },
  driver: { select: { id: true, licenseNumber: true, phone: true } },
} as const;

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async findAll(q: ListUsersQuery) {
    const where = {
      ...(q.role && { role: q.role }),
      ...(q.status && { status: q.status }),
      ...(q.search && {
        OR: [
          { name: { contains: q.search, mode: 'insensitive' as const } },
          { email: { contains: q.search, mode: 'insensitive' as const } },
        ],
      }),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.user.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (q.page - 1) * q.limit,
        take: q.limit,
        select: USER_SELECT,
      }),
      this.prisma.user.count({ where }),
    ]);
    return { items, total, page: q.page, limit: q.limit };
  }

  async findOne(id: string) {
    const user = await this.prisma.user.findUnique({ where: { id }, select: USER_SELECT });
    if (!user) throw new NotFoundException('Utilisateur introuvable');
    return user;
  }

  async create(dto: CreateUserDto, actorId: string) {
    const passwordHash = await argon2.hash(dto.password, { type: argon2.argon2id });
    try {
      const user = await this.prisma.user.create({
        data: {
          name: dto.name.trim(),
          email: dto.email.trim().toLowerCase(),
          passwordHash,
          role: dto.role,
          ...(dto.role === 'DRIVER' && {
            driver: { create: { licenseNumber: dto.licenseNumber!.trim(), phone: dto.phone } },
          }),
          ...(dto.role === 'STUDENT' && {
            student: { create: { studentNumber: dto.studentNumber!.trim(), phone: dto.phone } },
          }),
        },
        select: USER_SELECT,
      });
      await this.audit(actorId, 'USER_CREATED', { userId: user.id, role: user.role });
      return user;
    } catch (e) {
      this.rethrowConflict(e);
    }
  }

  async update(id: string, dto: UpdateUserDto, actorId: string) {
    const target = await this.prisma.user.findUnique({ where: { id }, select: { id: true, role: true, status: true } });
    if (!target) throw new NotFoundException('Utilisateur introuvable');

    const disabling = dto.status === 'DISABLED' && target.status === 'ACTIVE';
    const enabling = dto.status === 'ACTIVE' && target.status === 'DISABLED';
    if (disabling) await this.assertCanDisable(target, actorId);

    try {
      const user = await this.prisma.user.update({
        where: { id },
        data: { name: dto.name?.trim(), email: dto.email?.trim().toLowerCase(), status: dto.status },
        select: USER_SELECT,
      });
      // Un compte désactivé ne doit plus pouvoir renouveler sa session
      if (disabling) await this.revokeSessions(id);
      await this.audit(actorId, disabling ? 'USER_DISABLED' : enabling ? 'USER_ENABLED' : 'USER_UPDATED', {
        userId: id,
        fields: Object.keys(dto),
      });
      return user;
    } catch (e) {
      this.rethrowConflict(e);
    }
  }

  async resetPassword(id: string, newPassword: string, actorId: string) {
    await this.findOne(id);
    const passwordHash = await argon2.hash(newPassword, { type: argon2.argon2id });
    await this.prisma.$transaction([
      this.prisma.user.update({ where: { id }, data: { passwordHash } }),
      this.prisma.refreshToken.updateMany({ where: { userId: id, revokedAt: null }, data: { revokedAt: new Date() } }),
    ]);
    await this.audit(actorId, 'USER_PASSWORD_RESET', { userId: id });
  }

  private async assertCanDisable(target: { id: string; role: string }, actorId: string) {
    if (target.id === actorId) {
      throw new ConflictException('Vous ne pouvez pas désactiver votre propre compte');
    }
    if (target.role === 'ADMIN') {
      const others = await this.prisma.user.count({
        where: { role: 'ADMIN', status: 'ACTIVE', id: { not: target.id } },
      });
      if (others === 0) throw new ConflictException('Impossible de désactiver le dernier administrateur actif');
    }
    if (target.role === 'DRIVER') {
      const running = await this.prisma.trip.count({
        where: { driver: { userId: target.id }, status: { in: ['ACTIVE', 'PAUSED'] } },
      });
      if (running > 0) throw new ConflictException('Ce chauffeur a un trajet en cours');
    }
  }

  private revokeSessions(userId: string) {
    return this.prisma.refreshToken.updateMany({ where: { userId, revokedAt: null }, data: { revokedAt: new Date() } });
  }

  private audit(userId: string, action: string, details: object) {
    return this.prisma.auditLog.create({ data: { userId, action, details } });
  }

  private rethrowConflict(e: unknown): never {
    if ((e as { code?: string }).code === 'P2002') {
      throw new ConflictException('Cet e-mail, ce permis ou ce numéro étudiant est déjà utilisé');
    }
    throw e;
  }
}