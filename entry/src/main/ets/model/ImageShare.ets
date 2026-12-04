import { image } from '@kit.ImageKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { TEMPLATE_UTD } from './IncomingTemplate';
let shareFileSequence: number = 0;

export async function writeSharePixelMap(context: common.UIAbilityContext, pixel: image.PixelMap,
  opaque: boolean): Promise<string> {
  const path = context.cacheDir + '/share_' + Date.now() + '_' + ++shareFileSequence + (opaque ? '.jpg' : '.png');
  try {
    const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      const packer = image.createImagePacker();
      try { await packer.packToFile(pixel, file.fd, { format: opaque ? 'image/jpeg' : 'image/png', quality: opaque ? 94 : 100 }); }
      finally { await packer.release(); }
    } finally { await fileIo.close(file); }
    return path;
  } catch (error) {
    discardUnsharedImage(path).catch(() => {});
    throw error as Error;
  }
}

/** Call only on an app-owned temporary file that has not been offered to ShareKit. */
export async function discardUnsharedImage(path: string): Promise<void> {
  if (path) await fileIo.unlink(path);
}

/** Files offered to ShareKit outlive the panel; a receiver may still be reading them. */
export async function shareImageFile(context: common.UIAbilityContext, path: string, opaque: boolean,
  anchor: string, title: string): Promise<void> {
  const data = new systemShare.SharedData({ utd: opaque ? uniformTypeDescriptor.UniformDataType.JPEG :
    uniformTypeDescriptor.UniformDataType.PNG, uri: fileUri.getUriFromPath(path), title: title });
  await new systemShare.ShareController(data).show(context, { anchor: anchor, previewMode: systemShare.SharePreviewMode.DETAIL });
}

export async function sharePixelMap(context: common.UIAbilityContext, pixel: image.PixelMap, opaque: boolean, anchor: string): Promise<string> {
  const path = await writeSharePixelMap(context, pixel, opaque);
  await shareImageFile(context, path, opaque, anchor,
    anchor === 'shareCard' ? '我的卡片作品' : '我的画布 · created by 冰箱贴桌面小组件');
  return path;
}

export async function writeShareGif(context: common.UIAbilityContext, frames: image.PixelMap[],
  delayCs: number = 9): Promise<string> {
  if (frames.length === 0) throw new Error('没有可编码的动图帧');
  const path = context.cacheDir + '/share_' + Date.now() + '_' + ++shareFileSequence + '.gif';
  try {
    const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      const packer = image.createImagePacker();
      try {
        const opts: image.PackingOptionsForSequence = {
          frameCount: frames.length,
          delayTimeList: [Math.max(4, Math.round(delayCs))],
          disposalTypes: [1],
          loopCount: 0
        };
        await packer.packToFileFromPixelmapSequence(frames, file.fd, opts);
      } finally { await packer.release(); }
    } finally { await fileIo.close(file); }
    return path;
  } catch (error) {
    discardUnsharedImage(path).catch(() => {});
    throw error as Error;
  }
}

export async function shareGifFile(context: common.UIAbilityContext, path: string,
  anchor: string, title: string): Promise<void> {
  const data = new systemShare.SharedData({
    utd: uniformTypeDescriptor.UniformDataType.GIF,
    uri: fileUri.getUriFromPath(path),
    title: title
  });
  await new systemShare.ShareController(data).show(context, { anchor: anchor, previewMode: systemShare.SharePreviewMode.DETAIL });
}

export async function shareTemplateFile(context: common.UIAbilityContext, path: string, anchor: string): Promise<void> {
  const data=new systemShare.SharedData({utd:TEMPLATE_UTD,uri:fileUri.getUriFromPath(path),title:path.includes('/卡片_')?'可编辑卡片':'可编辑画布',description:'用冰箱贴打开，可继续编辑'});
  await new systemShare.ShareController(data).show(context,{anchor:anchor,previewMode:systemShare.SharePreviewMode.DETAIL});
}
