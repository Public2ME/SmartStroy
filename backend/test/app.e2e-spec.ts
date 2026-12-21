import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { AppModule } from './../src/app.module.js';
import { PrismaService } from './../src/prisma/prisma.service.js';

describe('AppController (e2e)', () => {
  let app: INestApplication<App>;
  const prismaMock = {
    user: {
      findUnique: vi.fn(),
      update: vi.fn(),
    },
    userRole: {
      findFirst: vi.fn(),
    },
  };

  beforeEach(async () => {
    process.env.JWT_SECRET ??= 'e2e-test-secret-not-for-production';
    prismaMock.user.findUnique.mockResolvedValue({
      id: '00000000-0000-4000-8000-000000000001',
      email: 'user@example.com',
      fullName: 'Test User',
      isActive: true,
      roles: [],
    });
    prismaMock.userRole.findFirst.mockResolvedValue(null);

    const moduleBuilder = Test.createTestingModule({
      imports: [AppModule],
    });
    moduleBuilder.overrideProvider(PrismaService).useValue(prismaMock);
    const moduleFixture: TestingModule = await moduleBuilder.compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();
  });

  it('/ (GET)', () => {
    return request(app.getHttpServer())
      .get('/')
      .expect(200)
      .expect('Hello World!');
  });

  it('rejects unauthenticated access to user management', () => {
    return request(app.getHttpServer()).get('/users').expect(401);
  });

  it('requires user-management permission for user routes', async () => {
    const token = await app
      .get(JwtService)
      .signAsync({ sub: '00000000-0000-4000-8000-000000000001' });

    await request(app.getHttpServer())
      .get('/users')
      .set('Authorization', `Bearer ${token}`)
      .expect(403);
  });

  it('updates user profile through the protected route', async () => {
    const userId = '00000000-0000-4000-8000-000000000001';
    prismaMock.userRole.findFirst.mockResolvedValueOnce({ userId });
    prismaMock.user.update.mockResolvedValue({
      id: userId,
      email: 'user@example.com',
      fullName: 'Updated User',
      isActive: true,
      createdAt: new Date(),
      roles: [],
    });
    const token = await app.get(JwtService).signAsync({ sub: userId });

    await request(app.getHttpServer())
      .patch(`/users/${userId}`)
      .set('Authorization', `Bearer ${token}`)
      .send({ fullName: 'Updated User' })
      .expect(200)
      .expect(({ body }) => {
        expect(body.fullName).toBe('Updated User');
      });

    expect(prismaMock.user.update).toHaveBeenCalledWith(
      expect.objectContaining({
        data: { fullName: 'Updated User' },
      }),
    );
  });

  it('validates login payloads', () => {
    return request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: 'not-an-email', password: '' })
      .expect(400);
  });

  afterEach(async () => {
    if (app) await app.close();
  });
});
