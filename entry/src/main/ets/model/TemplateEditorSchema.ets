import { FridgeCard } from './CardSchema';
import { isPetTemplate } from './CardTemplate';
import { isDepthClockTemplate, isDepthSubjectTemplate } from './TemplatePhotoComposition';
import { APPROVED_ALBUM_IDS } from './ApprovedAlbumScene';
import { WEATHER_KIND } from './WeatherData';

/**
 * Single source of truth for template customizer controls.
 * CardCustomizer renders controls strictly from this schema, and
 * tests/template-invariants.test.cjs verifies that every exposed control
 * actually affects the rendered scene (zero dead controls).
 */
export class TemplateEditorSchema {
  swatchUsesInk: boolean = false;
  supportsPalette: boolean = true;
  supportsPaper: boolean = true;
  supportsInk: boolean = true;
  supportsFilmTone: boolean = false;
  supportsClockInkToggle: boolean = false;
  /** 'none' | 'depth3' | 'cutout2' */
  photoModeKind: string = 'none';
  minPhotoZoom: number = 1;
  paperLabel: string = '底色';
  inkLabel: string = '主色';
  contentTabLabel: string = '内容设置';
}

const INK_SWATCH_TEMPLATES: string[] = [
  'day-curtain',
  'clock-flux',
  'flip',
  'lunar-seal',
  'album-record',
  'album-sleeve',
  'course-week',
  'mix-memory'
];

export function templateEditorSchema(card: FridgeCard): TemplateEditorSchema {
  const s = new TemplateEditorSchema();
  const t = card.template;
  if (!t) {
    s.supportsPalette = false;
    s.contentTabLabel = '内容设置';
    return s;
  }

  const id = t.id;
  const k = card.capability?.k ?? '';
  const isPhoto = isDepthSubjectTemplate(id);
  const isSpaceClock = id === 'pet-depth-clock' && t.petBackdrop === 'space';
  const isSubjectMode = t.photoMode === 'subject';

  s.swatchUsesInk = INK_SWATCH_TEMPLATES.includes(id);

  if (isPhoto) {
    s.photoModeKind = id === 'mix-memory' ? 'cutout2' : 'depth3';
    s.supportsFilmTone = id === 'mix-memory' ? !t.depth : !isSubjectMode;
    s.supportsPalette = isSubjectMode || id === 'mix-memory';
    s.supportsPaper = isSubjectMode || id === 'mix-memory';
    s.supportsInk = false;
    s.supportsClockInkToggle = id !== 'mix-memory';
    s.minPhotoZoom = (t.photoMode === 'photo' && id !== 'mix-memory') ? 1 : 0.4;
    s.paperLabel = id === 'mix-memory' ? '卡片底色' : '画报底色';
  } else if (APPROVED_ALBUM_IDS.includes(id)) {
    s.supportsPalette = false;
    s.supportsPaper = true;
    s.supportsInk = true;
  } else if (isSpaceClock) {
    s.supportsPalette = false;
    s.supportsPaper = false;
    s.supportsInk = true;
    s.inkLabel = '时间颜色';
  } else {
    s.supportsPalette = true;
    s.supportsPaper = true;
    s.supportsInk = id !== 'album-halo';
  }

  if (isPhoto) {
    s.contentTabLabel = id === 'mix-memory' ? '照片与纪念' : (isDepthClockTemplate(id) ? '景深构图' : '景深构图');
  } else if (id === 'pet-depth-clock') {
    s.contentTabLabel = '小贴与景深';
  } else if (id === 'pet-weather') {
    s.contentTabLabel = '小贴与天气';
  } else if (id === 'clock-bezel') {
    s.contentTabLabel = '表圈计时';
  } else if (id === 'anniversary-ritual') {
    s.contentTabLabel = '习惯打卡';
  } else if (k === 'album') {
    s.contentTabLabel = '专辑封面';
  } else if (k === WEATHER_KIND) {
    s.contentTabLabel = '城市天气';
  } else if (k === 'timetable') {
    s.contentTabLabel = '课表设置';
  } else if (k === 'agenda') {
    s.contentTabLabel = '日程待办';
  } else if (k === 'worldclock') {
    s.contentTabLabel = '世界城市';
  } else if (k === 'countdown' || k === 'anniversary') {
    s.contentTabLabel = '日期与标题';
  } else if (isPetTemplate(id)) {
    s.contentTabLabel = '小贴形象';
  } else {
    s.contentTabLabel = '内容设置';
  }

  return s;
}
