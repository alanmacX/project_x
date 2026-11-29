import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { taskpool } from '@kit.ArkTS';

export function validPetFrameId(id: string): boolean {
  return /^\d{13}-\d{6}$/.test(id);
}

export function petFramePath(filesDir: string, id: string): string {
  return id && validPetFrameId(id) ? filesDir + '/pet-frame-' + id + '.jpg' : '';
}

export async function savePetFramePhoto(uri: string, filesDir: string): Promise<string> {
  const id = Date.now().toString() + '-' + Math.floor(100000 + Math.random() * 900000).toString();
  const task = new taskpool.Task(prepareFramePhoto, uri, petFramePath(filesDir, id));
  await taskpool.execute(task);
  return id;
}

export async function removePetFramePhoto(filesDir: string, id: string): Promise<void> {
  const path = petFramePath(filesDir, id);
  if (path) await fileIo.unlink(path).catch((): void => {});
}

@Concurrent
async function prepareFramePhoto(uri: string, path: string): Promise<void> {
  const input = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
  let source: image.ImageSource | undefined;
  let pixels: image.PixelMap | undefined;
  let packer: image.ImagePacker | undefined;
  const temporary = path + '.tmp';
  try {
    source = image.createImageSource(input.fd);
    const info = await source.getImageInfo();
    const ratio = Math.min(1, 960 / Math.max(info.size.width, info.size.height));
    pixels = await source.createPixelMap({ desiredSize: {
      width: Math.max(1, Math.round(info.size.width * ratio)),
      height: Math.max(1, Math.round(info.size.height * ratio))
    }, editable: true });
    const size = (await pixels.getImageInfo()).size;
    const width = Math.min(size.width, Math.max(1, Math.floor(size.height * .8)));
    const height = Math.min(size.height, Math.max(1, Math.floor(width / .8)));
    await pixels.crop({ x: Math.floor((size.width - width) / 2), y: Math.floor((size.height - height) / 2),
      size: { width, height } });
    packer = image.createImagePacker();
    const output = await fileIo.open(temporary, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      await packer.packToFile(pixels, output.fd, { format: 'image/jpeg', quality: 92 });
    } finally {
      await fileIo.close(output);
    }
    await fileIo.rename(temporary, path);
  } finally {
    await fileIo.unlink(temporary).catch((): void => {});
    await pixels?.release();
    await source?.release();
    await packer?.release();
    await fileIo.close(input);
  }
}
