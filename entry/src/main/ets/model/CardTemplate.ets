import { CapBlock } from './CardSchema';
import { compositionSlot } from './CompositionCatalog';
/** Built-in designs. Artwork is local; data stays in the existing capability. */
export interface TemplateFreePlacement {x:number;y:number;w:number;h:number;rot:number;}
export interface CardTemplate {
    freePlacement?:TemplateFreePlacement;
    depthGrid?:string;
    clockPosition?:string;
    clockAuto?:boolean;
    clockInk?:string;
    photoFraming?:string;
    photoMode?: string;
    background?: string;
    sources?: CapBlock[];
    version: number;
    id: string;
    palette: string;
    fill: boolean;
    depth: boolean;
    petForeground?: boolean;
    petAppearance?: string;
    petBackdrop?: string;
    zoom: number;
    offsetX: number;
    offsetY: number;
}
export interface TemplateDefinition {
    id: string;
    kind: string;
    name: string;
    sources: string[];
}
export const ADAPTIVE_ALBUM_IDS: string[] = [
    'album-halo',
    'album-mat',
    'album-fullbleed',
    'album-bento',
    'album-swiss',
    'album-masthead',
    'album-crate'
];
export const PET_TEMPLATE_IDS: string[] = ['pet-depth-clock', 'pet-battery', 'pet-countdown', 'pet-timetable', 'pet-weather'];
export function isPetTemplate(id: string): boolean { return PET_TEMPLATE_IDS.includes(id); }

export const CURATED_FEATURED_IDS: string[] = [
    'portrait-magazine',
    'date-vignelli',
    'flip',
    'album-swiss',
    'clock-flux',
    'agenda-receipt',
    'day-curtain',
    'album-crate',
    'course-bento'
];
export const ALL_CARD_TEMPLATES: TemplateDefinition[] = [
    { "id": "clock-flux", "kind": "clock", "name": "潮汐反色", "sources": ["clock"] },
    { "id": "standby", "kind": "clock", "name": "浮字", "sources": ["clock"] },
    { "id": "clock-bezel", "kind": "clock", "name": "表圈", "sources": ["clock"] },
    { "id": "clock-duo", "kind": "clock", "name": "双叠", "sources": ["clock"] },
    { "id": "clock-solar", "kind": "clock", "name": "晨昏", "sources": ["clock"] },
    { "id": "clock-california", "kind": "clock", "name": "加州", "sources": ["clock"] },
    { "id": "dial", "kind": "clock", "name": "色盘", "sources": ["clock"] },
    { "id": "flip", "kind": "clock", "name": "翻页", "sources": ["clock"] },
    { "id": "portrait", "kind": "clock", "name": "景深照片", "sources": ["clock"] },
    { "id": "portrait-magazine", "kind": "clock", "name": "杂志景深", "sources": ["clock"] },
    { "id": "date-vignelli", "kind": "date", "name": "撕页巨字", "sources": ["date"] },
    { "id": "date-poster", "kind": "date", "name": "日历海报", "sources": ["date"] },
    { "id": "date-paper", "kind": "date", "name": "纸页", "sources": ["date"] },
    { "id": "date-strip", "kind": "date", "name": "一周", "sources": ["date"] },
    { "id": "calendar-month", "kind": "calendar", "name": "月历", "sources": ["calendar"] },
    { "id": "calendar-ledger", "kind": "calendar", "name": "月记", "sources": ["calendar"] },
    { "id": "calendar-week", "kind": "calendar", "name": "周历", "sources": ["calendar"] },
    { "id": "countdown-poster", "kind": "countdown", "name": "出发", "sources": ["countdown"] },
    { "id": "countdown-orbit", "kind": "countdown", "name": "环绕", "sources": ["countdown"] },
    { "id": "countdown-paper", "kind": "countdown", "name": "撕页", "sources": ["countdown"] },
    { "id": "anniversary-zine", "kind": "anniversary", "name": "景深画报", "sources": ["anniversary"] },
    { "id": "anniversary-photo", "kind": "anniversary", "name": "相遇", "sources": ["anniversary"] },
    { "id": "anniversary-type", "kind": "anniversary", "name": "记忆", "sources": ["anniversary"] },
    { "id": "anniversary-ritual", "kind": "anniversary", "name": "日印", "sources": ["anniversary"] },
    { "id": "day-curtain", "kind": "dayprogress", "name": "昼光推移", "sources": ["dayprogress"] },
    { "id": "day-rings", "kind": "dayprogress", "name": "三环", "sources": ["dayprogress"] },
    { "id": "day-dial", "kind": "dayprogress", "name": "一天", "sources": ["dayprogress"] },
    { "id": "day-timeline", "kind": "dayprogress", "name": "日线", "sources": ["dayprogress"] },
    { "id": "day-blocks", "kind": "dayprogress", "name": "时块", "sources": ["dayprogress"] },
    { "id": "year-dots", "kind": "yearprogress", "name": "年点", "sources": ["yearprogress"] },
    { "id": "year-arc", "kind": "yearprogress", "name": "年轮", "sources": ["yearprogress"] },
    { "id": "year-months", "kind": "yearprogress", "name": "十二月", "sources": ["yearprogress"] },
    { "id": "battery-ring", "kind": "battery", "name": "能量环", "sources": ["battery"] },
    { "id": "battery-cell", "kind": "battery", "name": "电芯", "sources": ["battery"] },
    { "id": "battery-segments", "kind": "battery", "name": "电格", "sources": ["battery"] },
    { "id": "agenda-receipt", "kind": "agenda", "name": "热敏小票", "sources": ["agenda"] },
    { "id": "agenda-timeblock", "kind": "agenda", "name": "时间胶囊", "sources": ["agenda"] },
    { "id": "agenda-editorial", "kind": "agenda", "name": "留白日程", "sources": ["agenda"] },
    { "id": "agenda-timeline", "kind": "agenda", "name": "时间轴", "sources": ["agenda"] },
    { "id": "agenda-paper", "kind": "agenda", "name": "手帐", "sources": ["agenda"] },
    { "id": "course-bento", "kind": "timetable", "name": "课表双拼", "sources": ["timetable"] },
    { "id": "course-next", "kind": "timetable", "name": "下节课", "sources": ["timetable"] },
    { "id": "course-week", "kind": "timetable", "name": "一周课表", "sources": ["timetable"] },
    { "id": "course-slips", "kind": "timetable", "name": "课程纸条", "sources": ["timetable"] },
    { "id": "world-dial", "kind": "worldclock", "name": "异地", "sources": ["worldclock"] },
    { "id": "world-duo", "kind": "worldclock", "name": "两地", "sources": ["worldclock"] },
    { "id": "world-type", "kind": "worldclock", "name": "时差", "sources": ["worldclock"] },
    { "id": "lunar-phase", "kind": "lunar", "name": "月相", "sources": ["lunar"] },
    { "id": "lunar-paper", "kind": "lunar", "name": "东方日历", "sources": ["lunar"] },
    { "id": "lunar-night", "kind": "lunar", "name": "月白", "sources": ["lunar"] },
    { "id": "lunar-seal", "kind": "lunar", "name": "朱印", "sources": ["lunar"] },
    { "id": "album-halo", "kind": "album", "name": "光晕微边", "sources": ["album"] },
    { "id": "album-mat", "kind": "album", "name": "留白画垫", "sources": ["album"] },
    { "id": "album-fullbleed", "kind": "album", "name": "满幅浮岛", "sources": ["album"] },
    { "id": "album-bento", "kind": "album", "name": "胶囊便当", "sources": ["album"] },
    { "id": "album-swiss", "kind": "album", "name": "瑞士网格", "sources": ["album"] },
    { "id": "album-masthead", "kind": "album", "name": "叠印画报", "sources": ["album"] },
    { "id": "album-crate", "kind": "album", "name": "唱片双叠", "sources": ["album"] },
    { "id": "album-standby", "kind": "album", "name": "黑胶电台", "sources": ["album"] },
    { "id": "album-record", "kind": "album", "name": "唱片", "sources": ["album"] },
    { "id": "album-cover", "kind": "album", "name": "封面", "sources": ["album"] },
    { "id": "album-sleeve-stage", "kind": "album", "name": "唱片封套", "sources": ["album"] },
    { "id": "album-ink", "kind": "album", "name": "对开", "sources": ["album"] },
    { "id": "album-sleeve", "kind": "album", "name": "唱片袋", "sources": ["album"] },
    { "id": "mix-nightstand", "kind": "ensemble", "name": "床头夜光", "sources": ["clock", "agenda", "battery"] },
    { "id": "mix-duo", "kind": "ensemble", "name": "双栏看板", "sources": ["clock", "countdown", "calendar"] },
    { "id": "mix-portrait", "kind": "ensemble", "name": "人物画报", "sources": ["clock", "date", "agenda"] },
    { "id": "mix-standby", "kind": "ensemble", "name": "桌边", "sources": ["clock", "calendar"] },
    { "id": "mix-modular", "kind": "ensemble", "name": "今日", "sources": ["clock", "agenda", "battery"] },
    { "id": "mix-study", "kind": "ensemble", "name": "课间", "sources": ["clock", "timetable", "dayprogress"] },
    { "id": "mix-travel", "kind": "ensemble", "name": "远行", "sources": ["worldclock", "countdown"] },
    { "id": "mix-memory", "kind": "ensemble", "name": "相片日历", "sources": ["anniversary", "date", "lunar"] },
    { "id": "pet-depth-clock", "kind": "clock", "name": "小贴景深", "sources": ["clock"] },
    { "id": "pet-battery", "kind": "battery", "name": "小贴电量", "sources": ["battery"] },
    { "id": "pet-countdown", "kind": "countdown", "name": "小贴倒数", "sources": ["countdown"] },
    { "id": "pet-timetable", "kind": "timetable", "name": "小贴课签", "sources": ["timetable"] },
    { "id": "pet-weather", "kind": "weatherLocal", "name": "小贴天气", "sources": ["weatherLocal"] }
];
// Retired designs are no longer offered, but saved canvases, Forms, and imports still resolve them.
const RETIRED_TEMPLATE_IDS: string[] = [
    'standby', 'clock-bezel', 'clock-duo', 'clock-solar', 'clock-california',
    'date-paper', 'anniversary-photo', 'day-rings', 'day-dial', 'year-arc',
    'battery-ring', 'battery-cell', 'battery-segments', 'world-dial', 'world-type',
    'lunar-phase', 'mix-travel',
    'date-poster', 'date-strip', 'calendar-month', 'calendar-ledger', 'calendar-week',
    'countdown-poster', 'countdown-orbit', 'countdown-paper', 'anniversary-zine', 'anniversary-type',
    'anniversary-ritual', 'day-timeline', 'day-blocks', 'year-dots', 'year-months',
    'agenda-editorial', 'agenda-timeline', 'agenda-paper', 'course-next', 'course-slips',
    'world-duo', 'lunar-paper', 'lunar-night', 'album-masthead', 'album-cover',
    'mix-nightstand', 'mix-portrait', 'mix-modular', 'mix-study', 'pet-countdown'
];
export const CARD_TEMPLATES: TemplateDefinition[] = ALL_CARD_TEMPLATES.filter(
    (definition: TemplateDefinition): boolean => !RETIRED_TEMPLATE_IDS.includes(definition.id)
);
export function templateDefinition(id: string): TemplateDefinition | undefined { const single=ALL_CARD_TEMPLATES.find(d=>d.id===id);if(single)return single;const slot=compositionSlot(id);return slot?{id:slot.id,kind:slot.kind,name:slot.role,sources:[slot.kind]}:undefined; }
export function normalizeTemplatePlacement(raw:TemplateFreePlacement|undefined):TemplateFreePlacement|undefined {
  if(!raw||![raw.x,raw.y,raw.w,raw.h,raw.rot].every((n:number)=>Number.isFinite(n))||raw.w<1||raw.h<1||raw.w>344||raw.h>1147)return undefined;
  return {x:raw.x,y:raw.y,w:raw.w,h:raw.h,rot:raw.rot};
}
export function normalizeCardTemplate(raw: CardTemplate | undefined): CardTemplate | undefined { if (!raw || raw.version !== 1 || !templateDefinition(raw.id))
    return undefined; const definition=templateDefinition(raw.id)!;const sources=definition.kind==='ensemble'?definition.sources.slice(1).map((k:string,index:number):CapBlock=>{const cap=raw.sources?.[index];return cap?.k===k?JSON.parse(JSON.stringify(cap)) as CapBlock:{k:k};}):undefined;return { freePlacement:normalizeTemplatePlacement(raw.freePlacement),depthGrid:typeof raw.depthGrid==='string'&&/^[0-9a-f]{256}$/i.test(raw.depthGrid)?raw.depthGrid.toLowerCase():undefined,clockPosition:['top-left','top','top-right','bottom-left','bottom','bottom-right'].includes(raw.clockPosition??'')?raw.clockPosition:'top',clockAuto:raw.clockAuto===true,clockInk:['#FFFFFF','#202222'].includes(raw.clockInk??'')?raw.clockInk:'',photoFraming:raw.photoFraming==='cover'?'cover':'fit',photoMode:raw.photoMode==='photo'?'photo':'subject',background:raw.background==='smart'?'smart':'template',sources:sources,version: 1, id: raw.id, palette: ['', 'cobalt', 'cream', 'ink'].includes(raw.palette) ? raw.palette : '', fill: raw.fill === true, depth: raw.depth !== false, petAppearance: isPetTemplate(raw.id) && (raw.petAppearance === 'space' || raw.petAppearance === 'photo') ? raw.petAppearance : undefined, petBackdrop: raw.id === 'pet-depth-clock' && raw.petBackdrop === 'space' ? 'space' : undefined, petForeground: (raw.id === 'pet-depth-clock' || raw.id === 'pet-weather') && raw.petForeground === false ? false : undefined, zoom: Math.max(.25, Math.min(4, Number.isFinite(raw.zoom) ? raw.zoom : 1)), offsetX: Math.max(-1, Math.min(1, Number.isFinite(raw.offsetX) ? raw.offsetX : 0)), offsetY: Math.max(-1, Math.min(1, Number.isFinite(raw.offsetY) ? raw.offsetY : 0)) }; }
export function newCardTemplate(id: string): CardTemplate { const cover = id === 'portrait-magazine' || id === 'mix-portrait' || id === 'anniversary-photo'; return { photoMode: cover ? 'photo' : 'subject', photoFraming: cover ? 'cover' : 'fit', background: 'template', version: 1, id, palette: '', fill: false, depth: true, petAppearance: isPetTemplate(id) ? 'space' : undefined, petBackdrop: id === 'pet-depth-clock' ? 'space' : undefined, zoom: 1, offsetX: 0, offsetY: 0 }; }
export function copyCardTemplate(raw: CardTemplate | undefined, includeSources:boolean=true): CardTemplate | undefined { return raw ? { freePlacement:normalizeTemplatePlacement(raw.freePlacement),depthGrid:raw.depthGrid,clockPosition:raw.clockPosition,clockAuto:raw.clockAuto,clockInk:raw.clockInk,photoFraming:raw.photoFraming,photoMode:raw.photoMode,background:raw.background,sources:includeSources&&raw.sources?JSON.parse(JSON.stringify(raw.sources)) as CapBlock[]:undefined, version: raw.version, id: raw.id, palette: raw.palette, fill: raw.fill, depth: raw.depth, petForeground: raw.petForeground, petAppearance: raw.petAppearance, petBackdrop: raw.petBackdrop, zoom: raw.zoom, offsetX: raw.offsetX, offsetY: raw.offsetY } : undefined; }
