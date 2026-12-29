import { validate } from 'class-validator';
import { CreateUserDto } from './create-user.dto.js';

describe('CreateUserDto', () => {
  it.each(['STOREKEEPER', 'DRIVER', 'WORKER'])(
    'accepts the %s role',
    async (roleCode) => {
      const dto = Object.assign(new CreateUserDto(), {
        email: 'user@example.by',
        fullName: 'Test User',
        password: 'long-enough-password',
        roleCode,
      });

      await expect(validate(dto)).resolves.toHaveLength(0);
    },
  );
});
