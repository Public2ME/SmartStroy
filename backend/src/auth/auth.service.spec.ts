import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../prisma/prisma.service.js';
import { AuthService } from './auth.service.js';
import { RegisterDto } from './dto/register.dto.js';

describe('AuthService', () => {
  const prisma = {
    user: { create: vi.fn() },
  };
  const service = new AuthService(
    prisma as unknown as PrismaService,
    new JwtService({ secret: 'test-secret-that-is-long-enough-for-tests' }),
  );

  beforeEach(() => {
    vi.clearAllMocks();
    prisma.user.create.mockResolvedValue({});
  });

  it('creates an inactive registration request without assigning a role', async () => {
    const registration: RegisterDto = {
      accountType: 'LEGAL_ENTITY',
      email: '  CONTACT@EXAMPLE.COM ',
      fullName: ' Contact Person ',
      phone: '+375 29 123 45 67',
      password: 'a-secure-password',
      companyName: ' Example Company ',
      taxId: ' 123456789 ',
      registrationCountry: 'RB',
    };

    await service.register(registration);

    const createCall = prisma.user.create.mock.calls[0]?.[0];
    expect(createCall.data).toMatchObject({
      email: 'contact@example.com',
      fullName: 'Contact Person',
      accountType: 'LEGAL_ENTITY',
      companyName: 'Example Company',
      taxId: '123456789',
      registrationCountry: 'RB',
      phone: '+375 29 123 45 67',
      isActive: false,
    });
    expect(createCall.data.passwordHash).not.toBe(registration.password);
    expect(createCall.data.roles).toBeUndefined();
  });
});
