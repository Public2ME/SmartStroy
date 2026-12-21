import { afterEach, describe, expect, it, vi } from 'vitest';
import { requiredEnv } from './required-env.js';

describe('requiredEnv', () => {
  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it('returns a configured value', () => {
    vi.stubEnv('TEST_REQUIRED_VALUE', 'configured');

    expect(requiredEnv('TEST_REQUIRED_VALUE')).toBe('configured');
  });

  it('throws a clear error for a missing or blank value', () => {
    vi.stubEnv('TEST_REQUIRED_VALUE', '  ');

    expect(() => requiredEnv('TEST_REQUIRED_VALUE')).toThrow(
      'Required environment variable "TEST_REQUIRED_VALUE" is not set.',
    );
  });
});
