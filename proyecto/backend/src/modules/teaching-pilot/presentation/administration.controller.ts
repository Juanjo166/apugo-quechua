import { Body, Controller, Get, Header, HttpCode, Inject, Param, Patch, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { readFileSync } from 'node:fs';
import { AuthenticatedRequest, FirebaseAuthGuard } from '../../identity/presentation/firebase-auth.guard.js';
import { AccountInput, GroupInput, isUuid, PilotError } from '../application/administration.js';
import { PostgresAdministration } from '../infrastructure/postgres-administration.js';
import { cursor } from './pilot-query.js';

function object(body: unknown, keys: string[]): Record<string, unknown> {
  if (body === null || typeof body !== 'object' || Array.isArray(body) ||
      Object.keys(body).length !== keys.length || keys.some(key => !Object.hasOwn(body, key))) {
    throw new PilotError('bad_request');
  }
  return body as Record<string, unknown>;
}

function uuid(value: unknown) {
  if (!isUuid(value)) throw new PilotError('bad_request');
  return value.toLowerCase();
}

function version(value: unknown, minimum: number) {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < minimum || value > 2147483647) {
    throw new PilotError('bad_request');
  }
  return value;
}

function roleChoice(body: unknown): 'teacher' | 'student' {
  const { role } = object(body, ['role']);
  if (role !== 'teacher' && role !== 'student') throw new PilotError('bad_request');
  return role;
}

function className(body: unknown): string {
  const { name } = object(body, ['name']);
  if (typeof name !== 'string' || name.trim().length < 1 || name.trim().length > 80) throw new PilotError('bad_request');
  return name.trim();
}

function joinCode(body: unknown): string {
  const { code } = object(body, ['code']);
  const value = typeof code === 'string' ? code.trim().toUpperCase() : '';
  if (!/^[A-HJ-NP-Z2-9]{6}$/.test(value)) throw new PilotError('bad_request');
  return value;
}

function account(body: unknown): AccountInput {
  const { role, status, version: expected } = object(body, ['role', 'status', 'version']);
  if ((role !== 'student' && role !== 'teacher' && role !== 'admin') || (status !== 'active' && status !== 'inactive')) {
    throw new PilotError('bad_request');
  }
  return { role, status, version: version(expected, 1) };
}

function group(body: unknown, creating: boolean): GroupInput {
  const { name, teacherId, studentIds, active, version: expected } = object(body, ['name', 'teacherId', 'studentIds', 'active', 'version']);
  if (typeof name !== 'string' || !name.trim() || [...name].length > 80 || name.includes('\0') ||
      typeof active !== 'boolean' || !Array.isArray(studentIds) || studentIds.length > 50) {
    throw new PilotError('bad_request');
  }
  const ids = studentIds.map(uuid).sort();
  const v = version(expected, creating ? 0 : 1);
  if (new Set(ids).size !== ids.length || (creating && v !== 0)) throw new PilotError('bad_request');
  return { name: name.trim(), teacherId: uuid(teacherId), studentIds: ids, active, version: v };
}

@Controller('api/v1/teaching-pilot')
@UseGuards(FirebaseAuthGuard)
export class TeachingAdministrationController {
  constructor(@Inject(PostgresAdministration) private readonly admin: PostgresAdministration) {}

  @Get('me')
  @Header('Cache-Control', 'no-store')
  async whoAmI(@Req() req: AuthenticatedRequest) {
    return { data: await this.admin.whoAmI(req.identity!.uid) };
  }

  /** SDD-011: cualquier cuenta elige ser profesor o estudiante. */
  @Post('me/role')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async selectRole(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.selectRole(req.identity!.uid, roleChoice(body)) };
  }

  @Get('admin/accounts')
  @Header('Cache-Control', 'no-store')
  accounts(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.admin.listAccounts(req.identity!.uid, cursor(query));
  }

  @Patch('admin/accounts/:id')
  @Header('Cache-Control', 'no-store')
  async updateAccount(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.updateAccount(req.identity!.uid, uuid(id), account(body)) };
  }

  @Get('admin/groups')
  @Header('Cache-Control', 'no-store')
  groups(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.admin.listGroups(req.identity!.uid, false, cursor(query));
  }

  @Post('admin/groups')
  @Header('Cache-Control', 'no-store')
  async createGroup(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.saveGroup(req.identity!.uid, undefined, group(body, true)) };
  }

  @Put('admin/groups/:id')
  @Header('Cache-Control', 'no-store')
  async replaceGroup(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Param('id') id: string, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.saveGroup(req.identity!.uid, uuid(id), group(body, false)) };
  }

  @Get('admin/audit')
  @Header('Cache-Control', 'no-store')
  audit(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.admin.listAudit(req.identity!.uid, cursor(query));
  }

  @Get('teacher/groups')
  @Header('Cache-Control', 'no-store')
  teacherGroups(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    return this.admin.listGroups(req.identity!.uid, true, cursor(query));
  }

  @Post('teacher/groups')
  @Header('Cache-Control', 'no-store')
  async createClass(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.createClass(req.identity!.uid, className(body)) };
  }

  @Get('student/groups')
  @Header('Cache-Control', 'no-store')
  studentClasses(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>) {
    cursor(query, false);
    return this.admin.listStudentClasses(req.identity!.uid);
  }

  @Post('student/groups/join')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  async joinClass(@Req() req: AuthenticatedRequest, @Query() query: Record<string, unknown>, @Body() body: unknown) {
    cursor(query, false);
    return { data: await this.admin.joinClass(req.identity!.uid, joinCode(body)) };
  }
}

@Controller('api/v1/teaching-pilot')
@UseGuards(FirebaseAuthGuard)
export class TeachingPilotContractController {
  @Get('openapi.json')
  @Header('Cache-Control', 'no-store')
  contract() {
    return JSON.parse(readFileSync('teaching-pilot.openapi.json', 'utf8'));
  }
}
