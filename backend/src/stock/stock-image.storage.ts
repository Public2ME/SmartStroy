import { BadRequestException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { mkdir, unlink, writeFile } from 'node:fs/promises';
import { basename, join, resolve } from 'node:path';

const imageLimit = 5 * 1024 * 1024;
const publicImagePrefix = '/uploads/stock-categories/';

export interface UploadedStockImage {
  buffer: Uint8Array;
  size: number;
}

export function stockImageDirectory() {
  return resolve(
    process.env.STOCK_UPLOAD_DIR ?? join(process.cwd(), 'uploads'),
    'stock-categories',
  );
}

export async function saveStockImage(file?: UploadedStockImage) {
  if (!file || file.size === 0 || file.size > imageLimit) {
    throw new BadRequestException('Выберите изображение размером до 5 МБ.');
  }
  const extension = imageExtension(file.buffer);
  if (!extension) {
    throw new BadRequestException(
      'Поддерживаются изображения PNG, JPG и WEBP.',
    );
  }

  await mkdir(stockImageDirectory(), { recursive: true });
  const filename = `${randomUUID()}.${extension}`;
  await writeFile(join(stockImageDirectory(), filename), file.buffer, {
    flag: 'wx',
  });
  return `${publicImagePrefix}${filename}`;
}

export async function removeStockImage(imageUrl: string) {
  if (!imageUrl.startsWith(publicImagePrefix)) return;
  const filename = basename(imageUrl);
  if (filename !== imageUrl.slice(publicImagePrefix.length)) return;

  try {
    await unlink(join(stockImageDirectory(), filename));
  } catch (error) {
    if (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      error.code === 'ENOENT'
    ) {
      return;
    }
    throw error;
  }
}

function imageExtension(buffer: Uint8Array) {
  if (
    buffer.length >= 8 &&
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47 &&
    buffer[4] === 0x0d &&
    buffer[5] === 0x0a &&
    buffer[6] === 0x1a &&
    buffer[7] === 0x0a
  ) {
    return 'png';
  }
  if (
    buffer.length >= 3 &&
    buffer[0] === 0xff &&
    buffer[1] === 0xd8 &&
    buffer[2] === 0xff
  ) {
    return 'jpg';
  }
  if (
    buffer.length >= 12 &&
    String.fromCharCode(...buffer.slice(0, 4)) === 'RIFF' &&
    String.fromCharCode(...buffer.slice(8, 12)) === 'WEBP'
  ) {
    return 'webp';
  }
  return null;
}
