export function requiredEnv(name: string): string {
  const value = process.env[name];

  if (!value || !value.trim()) {
    throw new Error(`Required environment variable "${name}" is not set.`);
  }

  return value;
}
