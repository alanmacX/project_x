import { CapBlock } from './CardSchema';
export function batteryLevel(cap:CapBlock):number {
  const n=cap.percent;return typeof n==='number'&&Number.isFinite(n)&&n>=0&&n<=100?Math.round(n):-1;
}
export function batteryStatus(cap:CapBlock):string {
  if(batteryLevel(cap)<0)return '等待电量';
  if(cap.refreshState==='failed')return '上次读数';
  if(cap.chargeState==='full')return '已充满';
  if(cap.charging)return '充电中';
  return batteryLevel(cap)<=20?'电量偏低':'本机电量';
}
export function batteryTint(cap:CapBlock,ink:string):string {
  if(cap.refreshState==='failed'||batteryLevel(cap)<0)return ink;
  if(cap.charging||cap.chargeState==='full')return '#3B8868';
  return batteryLevel(cap)<=20?'#C8443D':ink;
}

export const BATTERY_RING_START: number = 126;
export const BATTERY_RING_SWEEP: number = 288;

export interface BatteryRingPoint { x: number; y: number; }

export function batteryRingPoint(cx: number, cy: number, radius: number, percent: number): BatteryRingPoint {
  const angle = (BATTERY_RING_START + BATTERY_RING_SWEEP * Math.max(0, Math.min(100, percent)) / 100) * Math.PI / 180;
  return { x: cx + radius * Math.cos(angle), y: cy + radius * Math.sin(angle) };
}

/** A 288° arc leaves the bottom fifth open. Native Path commands use physical pixels; callers convert their vp diameter. */
export function batteryRingPath(diameter:number,percent:number=100):string {
  if(!Number.isFinite(diameter)||diameter<=0||!Number.isFinite(percent)||percent<=0)return '';
  const center=diameter/2,radius=diameter*.44;
  const sweep=BATTERY_RING_SWEEP*Math.min(100,percent)/100;
  const start=batteryRingPoint(center,center,radius,0),end=batteryRingPoint(center,center,radius,percent);
  return 'M '+start.x.toFixed(3)+' '+start.y.toFixed(3)+' A '+radius.toFixed(3)+' '+radius.toFixed(3)+' 0 '+(sweep>180?'1':'0')+' 1 '+end.x.toFixed(3)+' '+end.y.toFixed(3);
}

export function batteryRibbonWidth(sweep: number, progress: number, width: number, flare: number): number {
  const u = Math.max(0, Math.min(1, 1 - (sweep - progress) / Math.min(24, sweep * .76)));
  return width + flare * u * u * (3 - 2 * u);
}

/** Rounded annular strip with a continuous flare in its final degrees. */
export function batteryRibbonPath(cx: number, cy: number, radius: number, sweep: number, width: number, flare: number): string {
  if (sweep <= 0 || width <= 0) return '';
  const outside: string[] = [], inside: string[] = [];
  const count = Math.max(1, Math.ceil(sweep / 4));
  let tail = '';
  let nose = '';
  for (let i = 0; i <= count; i++) {
    const step = sweep * i / count, angle = (BATTERY_RING_START + step) * Math.PI / 180;
    const x = Math.cos(angle), y = Math.sin(angle);
    const half = batteryRibbonWidth(sweep, step, width, flare) / 2;
    outside.push((cx + x * (radius + half)).toFixed(2) + ' ' + (cy + y * (radius + half)).toFixed(2));
    inside.push((cx + x * (radius - half)).toFixed(2) + ' ' + (cy + y * (radius - half)).toFixed(2));
    const cap = half * 1.55;
    if (i === 0) tail = (cx + x * radius + y * cap).toFixed(2) + ' ' + (cy + y * radius - x * cap).toFixed(2);
    if (i === count) nose = (cx + x * radius - y * cap).toFixed(2) + ' ' + (cy + y * radius + x * cap).toFixed(2);
  }
  return 'M ' + outside.join(' L ') + ' Q ' + nose + ' ' + inside[count] +
    ' L ' + inside.slice(0, count).reverse().join(' L ') + ' Q ' + tail + ' ' + outside[0] + ' Z';
}

export class BatteryArcGlyph {
  character:string='';x:number=0;y:number=0;angle:number=0;
}
/** Read left to right through the bottom gap, with each glyph tangent to the same circle. */
export function batteryArcLabel(diameter:number,label:string,font:number):BatteryArcGlyph[] {
  const radius=diameter*.44,advance=font*.62,step=advance/radius;
  return Array.from(label).map((character:string,index:number)=>{
    const point=new BatteryArcGlyph(),offset=(index-(label.length-1)/2)*step;
    point.character=character;point.x=diameter*.5+radius*Math.sin(offset);
    point.y=diameter*.5+radius*Math.cos(offset);point.angle=-offset*180/Math.PI;
    return point;
  });
}

/** Opposite winding clips a true annulus; its centre reveals the photograph. */
export function batteryPaperMask(diameter:number,innerRadius:number):string {
  if(!Number.isFinite(diameter)||diameter<=0||!Number.isFinite(innerRadius))return '';
  const r=diameter/2,c=r,inner=Math.max(0,Math.min(r,innerRadius));
  return 'M '+(c+r)+' '+c+' A '+r+' '+r+' 0 1 1 '+(c-r)+' '+c+' A '+r+' '+r+' 0 1 1 '+(c+r)+' '+c+' Z M '+(c+inner)+' '+c+' A '+inner+' '+inner+' 0 1 0 '+(c-inner)+' '+c+' A '+inner+' '+inner+' 0 1 0 '+(c+inner)+' '+c+' Z';
}
/** A rounded annular segment: thin behind the dial, wider only under the numeric gap. */
export function batteryPaperArcMask(diameter:number,innerRadius:number,startDegrees:number,sweepDegrees:number):string {
  if(!Number.isFinite(diameter)||diameter<=0||!Number.isFinite(innerRadius)||!Number.isFinite(startDegrees)||!Number.isFinite(sweepDegrees)||sweepDegrees<=0)return '';
  if(sweepDegrees>=360)return batteryPaperMask(diameter,innerRadius);
  const r=diameter/2,c=r,inner=Math.max(0,Math.min(r,innerRadius)),cap=(r-inner)/2,start=startDegrees*Math.PI/180,end=(startDegrees+sweepDegrees)*Math.PI/180;
  const x0=c+r*Math.cos(start),y0=c+r*Math.sin(start),x1=c+r*Math.cos(end),y1=c+r*Math.sin(end),xi1=c+inner*Math.cos(end),yi1=c+inner*Math.sin(end),xi0=c+inner*Math.cos(start),yi0=c+inner*Math.sin(start),large=sweepDegrees>180?1:0;
  return 'M '+x0+' '+y0+' A '+r+' '+r+' 0 '+large+' 1 '+x1+' '+y1+' A '+cap+' '+cap+' 0 0 1 '+xi1+' '+yi1+' A '+inner+' '+inner+' 0 '+large+' 0 '+xi0+' '+yi0+' A '+cap+' '+cap+' 0 0 1 '+x0+' '+y0+' Z';
}
