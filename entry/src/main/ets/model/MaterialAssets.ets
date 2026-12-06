import { isGeneratedPetArtwork } from './PetTemplatePerformance';
import { sampleAlbumEdges } from './AlbumEdges';
import { imageColorRaster } from './BackgroundInputs';
import { importAlbumCover } from './AlbumWorker';
import { albumLibrary } from './AlbumRotation';
import { CanvasElement, CapBlock, ElementBox } from './CardSchema';
import { fileIo } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { taskpool } from '@kit.ArkTS';
import { extractSubject } from './SubjectShape';

export class MaterialAsset {
  id:string=''; name:string=''; original:string=''; subject:string=''; aspect:number=1;
  photoSource:boolean=true;
  albumEdges:string[]=[];
  albumCover:string=''; albumBackground:string=''; albumTitle:string=''; albumArtist:string=''; albumTint:string='';
  crop:ElementBox=new ElementBox(); category:string='照片'; tones:string[]=[];
}
let materialWriteSequence:number=0;
function materialTemp(path:string):string {return path+'.'+Date.now()+'_'+(++materialWriteSequence)+'.tmp';}
export function writeMaterialFile(path:string,value:string):void {
  const temporary=materialTemp(path);
  try {
    const file=fileIo.openSync(temporary,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE|fileIo.OpenMode.TRUNC);
    try{fileIo.writeSync(file.fd,value);fileIo.fsyncSync(file.fd);}finally{fileIo.closeSync(file);}
    fileIo.renameSync(temporary,path);
  }finally{try{fileIo.unlinkSync(temporary);}catch(_){}}
}
export async function writeMaterialFileAsync(path:string,value:string):Promise<void> {
  const temporary=materialTemp(path);
  try {
    const file=await fileIo.open(temporary,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE|fileIo.OpenMode.TRUNC);
    try{await fileIo.write(file.fd,value);await fileIo.fsync(file.fd);}finally{await fileIo.close(file);}
    await fileIo.rename(temporary,path);
  }finally{try{await fileIo.unlink(temporary);}catch(_){}}
}

// Keep a small tombstone for each removed source. Canvases and backups still
// own the referenced file and may be read into the library again later.
async function removedMaterialSources(filesDir:string):Promise<string[]>{
  const path=filesDir+'/material-library-removed.json';
  if(!fileIo.accessSync(path))return [];
  const raw=JSON.parse(await fileIo.readText(path)) as string[];
  if(!Array.isArray(raw))throw new Error('素材库删除记录无法读取');
  return raw;
}

export async function readExistingMaterials(filesDir:string,removed?:string[]):Promise<MaterialAsset[]|null>{
  const path=filesDir+'/material-library.json';
  if(!fileIo.accessSync(path))return null;
  const items=JSON.parse(await fileIo.readText(path)) as MaterialAsset[];
  if(!Array.isArray(items))throw new Error('素材库记录无法读取');
  const excluded=new Set(removed??await removedMaterialSources(filesDir));
  return items.filter(item=>!isGeneratedPetArtwork(item.original)&&!excluded.has(item.original));
}

export class MaterialAssets {
  items:MaterialAsset[]=[];
  private removed:string[]=[];
  private context:Context|null=null;
  private saveQueue:Promise<void>=Promise.resolve();
  private save():void {writeMaterialFile(this.context!.filesDir+'/material-library.json',JSON.stringify(this.items));}
  flushAsync():Promise<void>{
    if(!this.context)return Promise.resolve();
    const path=this.context.filesDir+'/material-library.json',payload=JSON.stringify(this.items);
    this.saveQueue=this.saveQueue.catch(()=>{}).then(()=>writeMaterialFileAsync(path,payload));
    return this.saveQueue;
  }
  async init(context:Context):Promise<void>{
    this.context=context;
    this.removed=await removedMaterialSources(context.filesDir);
    const existing=await readExistingMaterials(context.filesDir,this.removed);
    if(existing){this.items=existing;return;}
    const item=new MaterialAsset();item.id='sample-tabby';item.name='窗边的猫';item.category='示例';item.aspect=960/1480;
    item.original=await this.resource('sample-tabby.jpg');item.subject=await this.resource('sample-tabby-cutout.png');
    item.crop.x=0;item.crop.y=0;item.crop.w=1;item.crop.h=1;
    this.items=this.removed.includes(item.original)?[]:[item];await this.flushAsync();
  }
  async removeMany(ids:string[]):Promise<void>{
    if(!this.context||!ids.length)return;
    const selection=new Set(ids);
    const excluded=Array.from(new Set(this.removed.concat(this.items.filter(item=>selection.has(item.id)).map(item=>item.original))));
    await this.saveQueue.catch(()=>{});
    await writeMaterialFileAsync(this.context.filesDir+'/material-library-removed.json',JSON.stringify(excluded));
    this.removed=excluded;
    this.items=this.items.filter(item=>!selection.has(item.id));
    // The tombstone is the commit point; compact the old index on success.
    await this.flushAsync().catch(()=>{});
  }

  private async resource(name:string):Promise<string>{
    const path=this.context!.filesDir+'/'+name;
    if(!fileIo.accessSync(path)){const bytes=await this.context!.resourceManager.getRawFileContent(name),file=await fileIo.open(path,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE);try{await fileIo.write(file.fd,bytes.buffer);}finally{await fileIo.close(file);}}
    return 'file://'+path;
  }
  async importPhoto():Promise<MaterialAsset|null>{
    const result=await new photoAccessHelper.PhotoViewPicker().select({MIMEType:photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,maxSelectNumber:1});
    if(!result.photoUris.length)return null;
    const item=new MaterialAsset();item.id='material_'+Date.now()+'_'+(++materialWriteSequence);item.name='照片 '+(this.items.length+1);
    const path=this.context!.filesDir+'/'+item.id+'.jpg';
    try{
      const source=await fileIo.open(result.photoUris[0],fileIo.OpenMode.READ_ONLY);
      try{const target=await fileIo.open(path,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE|fileIo.OpenMode.TRUNC);try{await fileIo.copyFile(source.fd,target.fd);}finally{await fileIo.close(target);}}finally{await fileIo.close(source);}
      const file=await fileIo.open(path,fileIo.OpenMode.READ_ONLY),decoder=image.createImageSource(file.fd);
      try{const info=await decoder.getImageInfo();item.aspect=info.size.width>0&&info.size.height>0?info.size.width/info.size.height:1;}finally{await decoder.release();await fileIo.close(file);}
    }catch(e){
      fileIo.unlink(path).catch(()=>{});
      throw e as Error;
    }
    item.original='file://'+path;item.crop.x=0;item.crop.y=0;item.crop.w=1;item.crop.h=1;
    this.items.push(item);await this.flushAsync();return item;
  }
  async cutout(id:string):Promise<void>{const item=this.items.find((a:MaterialAsset):boolean=>a.id===id);if(!item)return;
    const result=await extractSubject(item.original,this.context!.filesDir);item.subject=result.src;item.crop=result.crop;item.aspect=result.sourceAspect;item.tones=[];await this.flushAsync();
  }
  remember(element:CanvasElement, persistNow:boolean=true):boolean{
    if(!element.src||element.text.startsWith('pet-pose-')||element.text==='pet-room-backdrop'||element.text==='pet-room-foreground'||
      isGeneratedPetArtwork(element.src)||this.removed.includes(element.src)||this.match(element.src))return false;
    const item=new MaterialAsset();item.id='saved_'+Date.now()+'_'+this.items.length;item.name='作品中的照片';item.original=element.src;item.subject=element.depthForeground;item.aspect=element.depthSourceAspect||1;item.crop=JSON.parse(JSON.stringify(element.depthCrop)) as ElementBox;
    this.items.push(item);if(persistNow)this.save();return true;
  }
  rememberAlbums(cap:CapBlock, persistNow:boolean=true):boolean{
    if(cap.k!=='album')return false;
    let changed=false;
    for(const album of albumLibrary(cap)){
      if(!album.cover||this.removed.includes(album.cover)||isGeneratedPetArtwork(album.cover))continue;
      let item=this.match(album.cover);
      if(!item){item=new MaterialAsset();item.id='album_'+Date.now()+'_'+this.items.length;item.original=album.cover;item.photoSource=false;item.aspect=1;item.crop.w=1;item.crop.h=1;this.items.push(item);}
      const name=item.name||album.title||'专辑封面',tint=album.tint||item.albumTint,edges=album.edges?.length?album.edges:(item.albumEdges??[]);
      if(item.category==='专辑'&&item.name===name&&item.albumCover===album.cover&&item.albumBackground===album.background&&
        item.albumTitle===album.title&&item.albumArtist===album.artist&&item.albumTint===tint&&(item.albumEdges??[]).join()===edges.join())continue;
      item.category='专辑';item.name=name;item.albumCover=album.cover;item.albumBackground=album.background;
      item.albumTitle=album.title;item.albumArtist=album.artist;item.albumTint=tint;item.albumEdges=edges.slice();changed=true;
    }
    if(changed&&persistNow)this.save();
    return changed;
  }
  async categorizeAlbum(item:MaterialAsset):Promise<void>{if(item.category!=='专辑')item.photoSource=true;item.category='专辑';await this.flushAsync();}
  async updateAlbumMeta(id:string,title:string,artist:string):Promise<void>{
    const item=this.items.find((a:MaterialAsset):boolean=>a.id===id);
    if(!item)return;
    item.albumTitle=title.trim().slice(0,160);
    item.albumArtist=artist.trim().slice(0,160);
    if(item.albumTitle)item.name=item.albumTitle;
    await this.flushAsync();
  }
  async prepareAlbum(item:MaterialAsset):Promise<void>{
    if(!item.albumCover||!item.albumBackground){
      const cap=JSON.parse(await taskpool.execute(new taskpool.Task(prepareMaterialAlbum,item.original,this.context!.filesDir)) as string) as CapBlock;
      item.albumCover=cap.albumCover??'';item.albumBackground=cap.albumBackground??'';item.albumTint=cap.readingTint??'';item.albumEdges=cap.albumEdges??[];
    }
    if(!item.albumEdges?.length && item.albumCover.startsWith('file://')){
      try{
        const raster=await imageColorRaster(item.albumCover);
        item.albumEdges=sampleAlbumEdges(raster.rgba,raster.width,raster.height);
      }catch(_){/* legacy material keeps its existing cover-derived wash */}
    }
    await this.categorizeAlbum(item);
  }
  match(src:string):MaterialAsset|undefined{return this.items.find((a:MaterialAsset):boolean=>a.original===src||a.subject===src||a.albumCover===src||(a.tones??[]).includes(src));}
  async tone(item:MaterialAsset,index:number):Promise<string>{
    if(index===0)return item.original;if(item.tones[index])return item.tones[index];
    const target=this.context!.filesDir+'/'+item.id+'_tone_'+index+'.png';
    item.tones[index]=await taskpool.execute(new taskpool.Task(toneMaterialPhoto,item.original,item.subject,JSON.stringify(item.crop),index,target)) as string;await this.flushAsync();return item.tones[index];
  }
}
@Concurrent
async function toneMaterialPhoto(src:string,maskSrc:string,cropJson:string,index:number,target:string):Promise<string>{
  const file=fileIo.openSync(src.slice(7),fileIo.OpenMode.READ_ONLY),decoder=image.createImageSource(file.fd);
  let pixel:image.PixelMap|null=null,mask:image.PixelMap|null=null,maskFile:fileIo.File|null=null,maskDecoder:image.ImageSource|null=null,packer:image.ImagePacker|null=null;
  try{
    const info=await decoder.getImageInfo(),ratio=Math.min(1,1024/Math.max(info.size.width,info.size.height)),w=Math.round(info.size.width*ratio),h=Math.round(info.size.height*ratio);
    pixel=await decoder.createPixelMap({desiredSize:{width:w,height:h},desiredPixelFormat:image.PixelMapFormat.RGBA_8888,editable:true});
    const stride=pixel.getBytesNumberPerRow(),buffer=new ArrayBuffer(stride*h);await pixel.readPixelsToBuffer(buffer);const bytes=new Uint8Array(buffer);
    const crop=JSON.parse(cropJson) as ElementBox;let maskBytes=new Uint8Array(0),mw=1,mh=1,ms=4;
    if(maskSrc){maskFile=fileIo.openSync(maskSrc.slice(7),fileIo.OpenMode.READ_ONLY);maskDecoder=image.createImageSource(maskFile.fd);mask=await maskDecoder.createPixelMap({desiredSize:{width:Math.max(1,Math.round(w*crop.w)),height:Math.max(1,Math.round(h*crop.h))},desiredPixelFormat:image.PixelMapFormat.RGBA_8888});const mi=await mask.getImageInfo();mw=mi.size.width;mh=mi.size.height;ms=mask.getBytesNumberPerRow();const mb=new ArrayBuffer(ms*mh);await mask.readPixelsToBuffer(mb);maskBytes=new Uint8Array(mb);}
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){
      const p=y*stride+x*4,r=bytes[p],g=bytes[p+1],b=bytes[p+2],l=r*.2126+g*.7152+b*.0722;
      const mx=Math.floor((x/w-crop.x)/crop.w*mw),my=Math.floor((y/h-crop.y)/crop.h*mh);
      const alpha=maskBytes.length&&mx>=0&&mx<mw&&my>=0&&my<mh?maskBytes[my*ms+mx*4+3]/255:0;
      const nr=index===4?l:index===1?r*1.05+12:index===2?r*.8:r*1.02+10;
      const ng=index===4?l:index===1?g*.96+4:index===2?g*.96+5:g*.86;
      const nb=index===4?l:index===1?b*.82:index===2?b*1.08+15:b*1.03+8;
      bytes[p]=Math.min(255,r*alpha+nr*(1-alpha));bytes[p]=Math.max(0,bytes[p]);
      bytes[p+1]=Math.min(255,g*alpha+ng*(1-alpha));bytes[p+1]=Math.max(0,bytes[p+1]);
      bytes[p+2]=Math.min(255,b*alpha+nb*(1-alpha));bytes[p+2]=Math.max(0,bytes[p+2]);
    }
    await pixel.writeBufferToPixels(buffer);packer=image.createImagePacker();const output=fileIo.openSync(target,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE|fileIo.OpenMode.TRUNC);
    try{await packer.packToFile(pixel,output.fd,{format:'image/png',quality:100});}finally{fileIo.closeSync(output);}
    return 'file://'+target;
  }finally{if(packer)await packer.release();if(pixel)await pixel.release();if(mask)await mask.release();if(maskDecoder)await maskDecoder.release();if(maskFile)fileIo.closeSync(maskFile);await decoder.release();fileIo.closeSync(file);}
}

/** Derive a square cover without modifying the reusable source photograph. */
@Concurrent
async function prepareMaterialAlbum(src:string,filesDir:string):Promise<string>{
  const input=fileIo.openSync(src.startsWith('file://')?src.slice(7):src,fileIo.OpenMode.READ_ONLY),decoder=image.createImageSource(input.fd);
  const temporary=filesDir+'/material_cover_'+Date.now()+'_'+Math.random().toString(36).slice(2)+'.jpg';let pixel:image.PixelMap|null=null,packer:image.ImagePacker|null=null;
  try{
    const info=await decoder.getImageInfo(),ratio=Math.min(1,1000/Math.max(info.size.width,info.size.height));
    const w=Math.max(1,Math.round(info.size.width*ratio)),h=Math.max(1,Math.round(info.size.height*ratio)),edge=Math.min(w,h);
    pixel=await decoder.createPixelMap({desiredSize:{width:w,height:h}});await pixel.crop({x:Math.floor((w-edge)/2),y:Math.floor((h-edge)/2),size:{width:edge,height:edge}});
    packer=image.createImagePacker();const file=fileIo.openSync(temporary,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE|fileIo.OpenMode.TRUNC);
    try{await packer.packToFile(pixel,file.fd,{format:'image/jpeg',quality:94});}finally{fileIo.closeSync(file);}
    return await importAlbumCover('file://'+temporary,JSON.stringify({k:'album'}),filesDir);
  }finally{if(pixel)await pixel.release();if(packer)await packer.release();await decoder.release();fileIo.closeSync(input);if(fileIo.accessSync(temporary))fileIo.unlinkSync(temporary);}
}
