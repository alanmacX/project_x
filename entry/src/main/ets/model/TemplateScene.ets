import { APPROVED_ALBUM_IDS, approvedAlbumColors, drawApprovedAlbum } from './ApprovedAlbumScene';
import { petLessonPosition, petTimetableColors, petTimetableScene } from './PetTimetableScene';
import { petPortraitTint } from './PetStagePalette';
import { weatherPointAt } from './WeatherData';
import { portraitPhotoFrame, photoClockLayout, photoClockDepthAllowed } from './TemplatePhotoComposition';
import { compositionDefinition, compositionOwner, compositionColors } from './CompositionCatalog';
import { templatePhotoBox, templateSubjectBox } from './TemplatePhotoGeometry';
import { validDay } from './HolidayCalendar';
import { activeAlbum, albumLibrary } from './AlbumRotation';
import { FridgeCard, CapBlock, CanvasElement } from './CardSchema';
import { ADAPTIVE_ALBUM_IDS, isPetTemplate } from './CardTemplate';
import { petBatteryFace, petCountdownPerformance, petPoseSource, petDuetOffset } from './PetTemplatePerformance';
import { deriveAlbumScheme } from './AlbumAdaptiveColor';
import { calendarCells, progressOf, daysLeftOf } from './CapabilityCalendar';
import { clockOffset, clockCity, lunarReading } from './TimeCapabilities';
import { agendaItems, timeText, semesterWeek, courseInstances } from './CapabilityData';
import { weekLessons } from './TimetableLayout';
import { TemplateMark, TemplateScene, copyTemplateMark } from './TemplateSceneTypes';
import { drawAppleWatchHands, drawNumeralsDuoPair, drawTactileTurntable } from './TemplateHorology';
import { batteryLevel, batteryStatus, batteryTint, batteryRibbonPath, BATTERY_RING_START, BATTERY_RING_SWEEP } from './BatteryPresentation';
import { petBatteryDial, petTemplatePortraitBox } from './TemplateActions';
import { compositionScene } from './CompositionScene';
export { TemplateMark, TemplateScene } from './TemplateSceneTypes';

function relativeLum(hex: string): number {
    if (!/^#[0-9A-Fa-f]{6}/.test(hex)) return 0.5;
    const ch = [parseInt(hex.slice(1, 3), 16), parseInt(hex.slice(3, 5), 16), parseInt(hex.slice(5, 7), 16)].map((v: number): number => {
        const s = v / 255;
        return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
    });
    return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
}

export function ensureReadableInk(bg: string, ink: string): string {
    const l1 = relativeLum(bg), l2 = relativeLum(ink);
    const cr = (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
    return cr >= 3.0 ? ink : templateContrastInk(bg);
}

export function templateColors(card: FridgeCard, tick: number = Date.now()): string[] {
    const base = presetTemplateColors(card, tick).slice();
    const id = card.template?.id ?? '';
    const hasPaper = /^#[0-9A-Fa-f]{6}$/.test(card.paper);
    const hasInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
    if (hasPaper) base[0] = card.paper;
    if (hasInk) base[1] = card.ink;
    else if (hasPaper && id !== 'pet-timetable' && id !== 'agenda-receipt') base[1] = ensureReadableInk(base[0], base[1]);
    return base;
}

function weatherArtwork(condition: string): string {
    if (condition.includes('雪')) return 'snow';
    if (condition.includes('雨') || condition.includes('雷')) return 'rain';
    return condition.includes('晴') ? 'sunny' : 'cloudy';
}
function presetTemplateColors(card: FridgeCard, tick: number): string[] {
    const id = card.template?.id ?? '', p = card.template?.palette ?? '';
    if (id === 'pet-timetable') {
        const phase = petLessonPosition(card.capability ?? { k: 'timetable' }, tick, card.w / Math.max(1, card.h) >= 1.5).phase;
        return petTimetableColors(p, phase);
    }
    if (APPROVED_ALBUM_IDS.includes(id)) return approvedAlbumColors(id, activeAlbum(card.capability ?? { k: 'album' }, tick));
    if (id === 'pet-weather') {
        if (p === 'cream') return ['#F2DCC3', '#382618', '#E3BC9A'];
        if (p === 'cobalt') return ['#C9D9EE', '#203954', '#9DB4D7'];
        if (p === 'ink') return ['#30394E', '#F4F4FB', '#20283E'];
        const snapshot = card.capability?.weatherSnapshot;
        const art = weatherArtwork(snapshot ? weatherPointAt(snapshot, tick).condition : '');
        if (art === 'sunny') return ['#F5D49D', '#3B2B22', '#E9BD87'];
        if (art === 'rain') return ['#BDCEDD', '#1A3041', '#A4BACF'];
        if (art === 'snow') return ['#DCEAF4', '#223549', '#BFD5E5'];
        return ['#E0E3EF', '#252C3C', '#C5CDE2'];
    }
    const face = compositionDefinition(id) ?? compositionOwner(id);
    if (face) return compositionColors(face.id, p);

    if (ADAPTIVE_ALBUM_IDS.includes(id)) {
        const cap: CapBlock = card.capability ?? { k: 'album' };
        const album = activeAlbum(cap);
        const scheme = deriveAlbumScheme(album.tint || cap.readingTint || '#2855BC');
        if (p === 'cream') return id === 'album-bento' ? ['#F5EFE4', '#2C241B', scheme.posterBg] : [scheme.lightSurface, scheme.lightInk, scheme.posterBg];
        if (p === 'ink') return [scheme.darkSurface, scheme.darkInk, scheme.accentBg];
        if (p === 'cobalt') return (id === 'album-swiss' || id === 'album-fullbleed') ? [scheme.accentBg, scheme.accentInk, scheme.posterBg] : [scheme.posterBg, scheme.posterInk, scheme.accentBg];
        if (id === 'album-swiss' || id === 'album-fullbleed' || id === 'album-halo' || id === 'album-mat') return [scheme.posterBg, scheme.posterInk, scheme.accentBg];
        if (id === 'album-masthead') return [scheme.accentBg, scheme.accentInk, scheme.posterBg];
        if (id === 'album-bento') return [scheme.lightSurface, scheme.lightInk, scheme.posterBg];
        if (id === 'album-crate') return ['#2B231D', '#F5EFE4', scheme.accentBg];
        return [scheme.darkSurface, scheme.darkInk, scheme.accentBg];
    }
    if (id === 'dial') {
        if (p === 'cobalt') return ['#16223A', '#FFFAF0', '#638ED9'];
        if (p === 'cream') return ['#EFE7D8', '#2E2620', '#DB8D9E'];
        if (p === 'ink') return ['#16191C', '#FFFAF0', '#AA8CE0'];
        return ['#171A1D', '#FFFAF0', '#D07DE8'];
    }

    if (id === 'clock-flux') {
        if (p === 'cream') return ['#F4EADC', '#8B3D30', '#FFF5E5'];
        if (p === 'cobalt') return ['#101E39', '#A6BDFF', '#17244A'];
        if (p === 'ink') return ['#141A19', '#D4E6A8', '#252E21'];
        return ['#142224', '#C4DCCF', '#263F36'];
    }
    if (id === 'date-vignelli') {
        if (p === 'cream') return ['#F6F5F0', '#111318', '#111318'];
        if (p === 'cobalt') return ['#2E5BFF', '#FFFFFF', '#0B0D14'];
        if (p === 'ink') return ['#12141A', '#F6F5F0', '#E11D48'];
        return ['#F6F5F0', '#111318', '#E11D48'];
    }
    if (id === 'day-curtain') {
        if (p === 'cream') return ['#F7F4EF', '#E11D48', '#FFFFFF'];
        if (p === 'cobalt') return ['#F4F5F8', '#2E5BFF', '#FFFFFF'];
        if (p === 'ink') return ['#0C0F14', '#34D399', '#0C0F14'];
        return ['#101218', '#FACC15', '#101218'];
    }
    if (id === 'agenda-timeblock') {
        if (p === 'cream') return ['#FFF5F6', '#241217', '#F43F5E'];
        if (p === 'cobalt') return ['#0E1016', '#F1F5F9', '#2563EB'];
        if (p === 'ink') return ['#0D1311', '#ECFDF5', '#10B981'];
        return ['#F3F4F8', '#161822', '#5B5BD6'];
    }
    if (id === 'agenda-receipt') {
        if (p === 'cream') return ['#DDD6C8', '#16181D', '#2563EB'];
        if (p === 'cobalt') return ['#1E2430', '#16181D', '#2563EB'];
        if (p === 'ink') return ['#221E25', '#16181D', '#E11D48'];
        return ['#23262F', '#16181D', '#D92D20'];
    }
    if (id === 'course-bento') {
        if (p === 'cream') return ['#FFF5F6', '#241217', '#F43F5E'];
        if (p === 'cobalt') return ['#ECFDF5', '#064E3B', '#10B981'];
        if (p === 'ink') return ['#0F1219', '#F8FAFC', '#3B82F6'];
        return ['#F2F3F8', '#14161F', '#2563EB'];
    }
    if (id === 'anniversary-zine') {
        if (p === 'cream') return ['#FDE68A', '#111827', '#111827'];
        if (p === 'cobalt') return ['#A7F3D0', '#064E3B', '#064E3B'];
        if (p === 'ink') return ['#14161E', '#FFFFFF', '#F43F5E'];
        return ['#1D4ED8', '#FFFFFF', '#111827'];
    }
    if (id === 'clock-bezel') {
        if (p === 'cobalt') return ['#0E182E', '#F3EFE6', '#F0BE59'];
        if (p === 'cream') return ['#E6E4DC', '#252824', '#D8572A'];
        if (p === 'ink') return ['#0C1310', '#ECF5EE', '#9CEB88'];
        return ['#0D0F13', '#F3F0E8', '#FF5A32'];
    }
    if (id === 'anniversary-ritual') {
        if (p === 'cobalt') return ['#23429E', '#F5EDDA', '#F0BE59'];
        if (p === 'cream') return ['#F2ECE0', '#3A3127', '#A83E2E'];
        if (p === 'ink') return ['#16191C', '#EEE8D8', '#B8CD85'];
        return ['#DADF39', '#222E18', '#CF4B2E'];
    }
    if (p === 'cobalt')
        return ['#2443A2', '#F5EDDA', '#EABB65'];
    if (p === 'cream')
        return ['#EFE7D8', '#40382C', '#B75C3D'];
    if (p === 'ink')
        return ['#16191C', '#EEE8D8', '#B8CD85'];
    if (id === 'clock-duo')
        return ['#0C0E12', '#F2EEE4', '#FF5A36'];
    if (id === 'clock-solar')
        return ['#0C1A30', '#F6F1E7', '#F59E42'];
    if (id === 'clock-california')
        return ['#141D2B', '#F2E5CA', '#E07A38'];
    if (id === 'portrait-magazine')
        return ['#182230', '#F7F4EC', '#E59560'];
    if (id === 'day-rings')
        return ['#0B0D11', '#F5F2EA', '#FA114F'];
    if (id === 'lunar-phase')
        return ['#090E1A', '#F4EFE4', '#E5B96E'];
    if (id === 'album-standby')
        return ['#ECE8DE', '#222426', '#E05334'];
    if (['standby', 'calendar-month', 'flip', 'countdown-orbit', 'mix-modular'].includes(id))
        return ['#17191D', '#F0EEE5', '#DFA471'];
    if (['day-timeline', 'world-duo', 'lunar-night'].includes(id))
        return ['#20344B', '#EEF4FA', '#A5CEF2'];
    if (id === 'dial')
        return ['#BBCFDA', '#FFFAF0', '#E782BA'];
    if (id === 'date-poster')
        return ['#EF593C', '#FFF4DB', '#FFF4DB'];
    if (id === 'countdown-poster')
        return ['#DADF39', '#26321C', '#26321C'];
    if (id === 'anniversary-type')
        return ['#3649BF', '#F9E7BE', '#F9E7BE'];
    if (id === 'year-arc')
        return ['#34253C', '#F0E5F2', '#C69ED6'];
    if (id === 'battery-ring')
        return ['#111A15', '#B4EF9E', '#B4EF9E'];
    if (id === 'battery-cell')
        return ['#CCE7D5', '#1B523B', '#83BE96'];
    if (id === 'battery-segments')
        return ['#D5D8B2', '#35452E', '#35452E'];
    if (id === 'course-next')
        return ['#E8A8BA', '#542339', '#8C5267'];
    if (id === 'lunar-seal')
        return ['#AB3F32', '#F6E7D3', '#F6E7D3'];
    if (['portrait', 'anniversary-photo', 'date-strip'].includes(id))
        return ['#C9D3B9', '#283D2C', '#52734A'];
    if (isPetTemplate(id)) return ['#F2EBE0', '#302820', '#836045'];
    if (id === 'album-record')
        return ['#D87C4E', '#38231B', '#273F85'];
    if (id === 'album-cover')
        return ['#1C2C63', '#E9EDFF', '#A4B7EA'];
    return ['#F1EDE3', '#403B30', '#9A6048'];
}
export function templateContrastInk(color:string):string {const light=parseInt(color.slice(1,3),16)*.2126+parseInt(color.slice(3,5),16)*.7152+parseInt(color.slice(5,7),16)*.0722;return light>155?'#26312A':'#FFFFFF';}
export function templatePhoto(card: FridgeCard): CanvasElement | undefined { return card.elements.find(e => e.kind === 'image' && e.src.length > 0 && e.text !== 'pet-room-backdrop' && e.text !== 'pet-room-foreground'); }

function blendBatteryPigment(base: string, light: string, amount: number): string {
    let mixed = '#';
    for (let i = 1; i <= 5; i += 2) {
        const a = parseInt(base.slice(i, i + 2), 16), b = parseInt(light.slice(i, i + 2), 16);
        mixed += ('0' + Math.round(a + (b - a) * amount).toString(16)).slice(-2);
    }
    return mixed;
}

function clipMark(m: TemplateMark, x: number, y: number, w: number, h: number): TemplateMark {
    m.clipX = x;
    m.clipY = y;
    m.clipW = Math.max(0.1, w);
    m.clipH = Math.max(0.1, h);
    return m;
}

/** Logical 300-square (or 300x150 wide) scene. All hosts consume the same positions and reading data. */
export function cardTemplateScene(card: FridgeCard, tick: number): TemplateScene {
    tick = Number.isFinite(tick)&&tick>0?tick:Date.now();
    if (card.template?.id === 'pet-timetable') return petTimetableScene(card,tick,card.w/Math.max(1,card.h)>=1.5);
    const composed=compositionScene(card,tick);if(composed)return composed;
    const s = new TemplateScene(), colors = templateColors(card, tick);
    s.background = colors[0];
    s.ink = colors[1];
    s.accent = colors[2];
    const cap: CapBlock = card.capability ?? { k: 'clock' };
    const id = card.template?.id ?? '', wide = card.w / Math.max(1, card.h) >= 1.5;
    const now = new Date(tick || Date.now()), zone = cap.zone ?? 'Asia/Shanghai', zoned = cap.k==='worldclock'?new Date(tick-clockOffset(zone,tick)*3600000):now;
    const hour = cap.k === 'worldclock' ? zoned.getUTCHours() : now.getHours(), minute = cap.k === 'worldclock' ? zoned.getUTCMinutes() : now.getMinutes(), hh = ('0' + hour).slice(-2), mm = ('0' + minute).slice(-2), day = now.getDate(), month = now.getMonth() + 1, year = now.getFullYear(), week = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'][now.getDay()], shortWeek = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][now.getDay()];
    const add = (kind: string, x: number, y: number, w: number, h: number, color: string = s.ink): TemplateMark => { const m = new TemplateMark(); m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color; s.marks.push(m); return m; };
    const text = (value: string, x: number, y: number, size: number = 16, color: string = s.ink, width: number = 250, align: string = 'left', weight: number = 400): TemplateMark => { const m = add('text', x, y, Math.max(1,Math.min(width,300-x)), Math.max(1,Math.min(size*1.2,s.height-y)), color); m.text = value.trim().replace(/\s+/g,' '); m.size = size; m.align = align; m.weight = weight; return m; };
    const rect = (x: number, y: number, w: number, h: number, color: string, r: number = 0): TemplateMark => { const m = add('rect', x, y, Math.max(0, w), Math.max(0, h), color); m.r = r; return m; };
    const arc = (x: number, y: number, r: number, start: number, sweep: number, color: string, width: number): TemplateMark => { const m = add('arc', x, y, r * 2, r * 2, color); m.r = r; m.start = start; m.sweep = sweep; m.stroke = width; return m; };
    const line = (x: number, y: number, a: number, b: number, color: string = s.ink, width: number = 1): TemplateMark => { const m = add('line', x, y, a, b, color); m.stroke = width; return m; };
    const image = (src: string, x: number, y: number, w: number, h: number, layer: number = 1, r: number = 0): TemplateMark | null => { if (!src) return null; const m = add('image', x, y, Math.max(0, w), Math.max(0, h)); m.src = src; m.layer = layer; m.r = r; return m; };
    const date = (): void => { text(month + '月' + day + '日', 24, 270, 12); text(week, 190, 270, 12, s.ink, 86, 'right'); };
    const photo = templatePhoto(card), personal = card.template!;
    const drawDial = (cx: number = 150, cy: number = 150, r: number = 122): void => { for (let i = 0; i < 60; i++) {
        const a = i * Math.PI / 30, inner = r - (i % 5 === 0 ? 10 : 4);
        const m = line(cx + Math.sin(a) * inner, cy - Math.cos(a) * inner, cx + Math.sin(a) * r, cy - Math.cos(a) * r, s.ink, i % 5 === 0 ? 1.5 : .6);
        m.opacity = i % 5 === 0 ? .8 : .35;
    } for (let i = 0; i < 4; i++) {
        const a = i * Math.PI / 2;
        text(['12', '3', '6', '9'][i], cx + Math.sin(a) * r * .75 - 18, cy - Math.cos(a) * r * .75 - 10, 19, s.ink, 36, 'center');
    } const hand = (a: number, len: number, width: number, color: string): void => { const rad = a * Math.PI / 180; line(cx, cy, cx + Math.sin(rad) * len, cy - Math.cos(rad) * len, color, width); }; hand((hour % 12) * 30 + minute / 2, r * .53, 6, s.ink); hand(minute * 6, r * .76, 3.5, s.ink); add('circle', cx - 3, cy - 3, 6, 6, s.accent); };
    const monthGrid = (): void => { const cells = calendarCells(now); ['日', '一', '二', '三', '四', '五', '六'].forEach((n, i) => { text(n, 18 + i * 39, 67, 12, s.ink, 30, 'center').opacity = .5; }); cells.forEach((n, i) => { if (!n)
        return; const x = 18 + i % 7 * 39, y = 96 + Math.floor(i / 7) * 32; if (n === day)
        add('circle', x + 2, y - 2, 26, 26, s.accent); text(String(n), x, y, 14, n === day ? templateContrastInk(s.accent) : s.ink, 30, 'center'); }); };
    const ring = (p: number, value: string, label: string): void => { arc(150, 142, 108, 0, 360, s.ink, 8).opacity = .12; arc(150, 142, 108, -90, Math.max(0, Math.min(1, p)) * 360, s.accent, 8); text(value, 35, 100, 65, s.ink, 230, 'center', 600); text(label, 30, 195, 14, s.ink, 240, 'center'); };
    const dayP = progressOf('dayprogress', now), yearP = progressOf('yearprogress', now), left = cap.date&&validDay(cap.date) ? daysLeftOf(cap.date, tick) : null;

    /* ========================================================================
       Wave 1 · Wave 2 · Wave 3 · Wave 5 Curated High-Taste Templates (14)
       ======================================================================== */
    if (APPROVED_ALBUM_IDS.includes(id)) {
        drawApprovedAlbum(card, tick, s, wide);
        return s;
    }
    if (id === 'clock-flux') {
        s.height = wide ? 150 : 300;
        const tideRatio = Math.max(0.18, Math.min(0.82, 1 - dayP));
        const tideY = Math.round(s.height * tideRatio);
        const invInk = ensureReadableInk(s.ink, s.accent);
        if (wide) {
            const topNum = text(hh + ':' + mm, 14, 18, 98, s.ink, 272, 'center', 900);
            topNum.font = 'digits';
            clipMark(topNum, 0, 0, 300, tideY);
            rect(0, tideY, 300, s.height - tideY, s.ink, 0);
            const botNum = text(hh + ':' + mm, 14, 18, 98, invInk, 272, 'center', 900);
            botNum.font = 'digits';
            clipMark(botNum, 0, tideY, 300, s.height - tideY);
        } else {
            const h1 = text(hh, 16, 16, 122, s.ink, 268, 'center', 900); h1.font = 'digits'; clipMark(h1, 0, 0, 300, tideY);
            const m1 = text(mm, 16, 148, 122, s.ink, 268, 'center', 900); m1.font = 'digits'; clipMark(m1, 0, 0, 300, tideY);
            rect(0, tideY, 300, 300 - tideY, s.ink, 0);
            const h2 = text(hh, 16, 16, 122, invInk, 268, 'center', 900); h2.font = 'digits'; clipMark(h2, 0, tideY, 300, 300 - tideY);
            const m2 = text(mm, 16, 148, 122, invInk, 268, 'center', 900); m2.font = 'digits'; clipMark(m2, 0, tideY, 300, 300 - tideY);
        }
        return s;
    }
    if (id === 'date-vignelli') {
        s.height = wide ? 150 : 300;
        const headInk = templateContrastInk(s.accent);
        if (wide) {
            rect(0, 0, 142, 150, s.accent, 0);
            const num = text(('0' + day).slice(-2), 8, 20, 96, headInk, 126, 'center', 900); num.font = 'digits';
            text(month + '月', 158, 24, 32, s.ink, 126, 'left', 800);
            text(shortWeek, 158, 96, 24, s.ink, 126, 'left', 700);
        } else {
            rect(0, 0, 300, 84, s.accent, 0);
            text(month + '月', 24, 26, 28, headInk, 124, 'left', 800);
            text(shortWeek, 164, 26, 28, headInk, 112, 'right', 800);
            const num = text(('0' + day).slice(-2), 16, 98, 156, s.ink, 268, 'center', 900); num.font = 'digits';
        }
        return s;
    }
    if (id === 'day-curtain') {
        s.height = wide ? 150 : 300;
        const pct = Math.max(0, Math.min(100, Math.floor(dayP * 100)));
        const cx = Math.max(18, Math.min(282, Math.round(300 * dayP)));
        const label = pct + '%';
        const fSize = wide ? 88 : 116;
        const ty = wide ? 26 : 84;
        const invInk = ensureReadableInk(s.ink, s.accent);
        const baseT = text(label, 14, ty, fSize, s.ink, 272, 'center', 900); baseT.font = 'digits'; clipMark(baseT, cx, 0, 300 - cx, s.height);
        rect(0, 0, cx, s.height, s.ink, 0);
        const fillT = text(label, 14, ty, fSize, invInk, 272, 'center', 900); fillT.font = 'digits'; clipMark(fillT, 0, 0, cx, s.height);
        return s;
    }
    if (id === 'agenda-timeblock') {
        s.height = wide ? 150 : 300;
        const events = agendaItems(cap, tick);
        const first = events[0], second = events[1];
        const cardInk = templateContrastInk(s.accent);
        const darkMode = templateContrastInk(s.background) === '#FFFFFF';
        const subBg = darkMode ? '#1A202C' : '#FFFFFF';
        const subInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink) ? s.ink : (darkMode ? '#F8FAFC' : '#14161D');
        const prog = first && first.end > first.start ? Math.max(0, Math.min(1, (tick - first.start) / (first.end - first.start))) : 0;
        if (wide) {
            rect(12, 12, 172, 126, s.accent, 22);
            if (prog > 0) rect(12, 12, 172 * prog, 126, '#FFFFFF22', 22);
            text(first ? (first.allDay ? '全天' : timeText(first.start)) : hh + ':' + mm, 26, 24, 19, cardInk, 140, 'left', 800);
            const t1 = text(first ? first.title : '暂无日程', 26, 62, 22, cardInk, 144, 'left', 800); t1.lines = 2; t1.h = 58;
            rect(194, 12, 94, 126, subBg, 22);
            text(second ? (second.allDay ? '全天' : timeText(second.start)) : '接下来', 206, 24, 17, s.accent, 70, 'left', 700);
            const t2 = text(second ? second.title : '暂无后续', 206, 62, 18, subInk, 70, 'left', 700); t2.lines = 2; t2.h = 56;
        } else {
            rect(16, 16, 268, 184, s.accent, 28);
            if (prog > 0) rect(16, 16, 268 * prog, 184, '#FFFFFF22', 28);
            text(first ? (first.allDay ? '全天' : timeText(first.start)) : hh + ':' + mm, 34, 34, 22, cardInk, 160, 'left', 800);
            add('circle', 248, 38, 14, 14, cardInk);
            const t1 = text(first ? first.title : '暂无日程', 34, 88, 30, cardInk, 232, 'left', 800); t1.lines = 2; t1.h = 82;
            rect(16, 212, 268, 72, subBg, 24);
            text(second ? second.title : '暂无后续', 34, 234, 20, subInk, 166, 'left', 700);
            text(second ? (second.allDay ? '全天' : timeText(second.start)) : shortWeek, 204, 234, 19, s.accent, 64, 'right', 800);
        }
        return s;
    }
    if (id === 'agenda-receipt') {
        s.height = wide ? 150 : 300;
        const all = agendaItems(cap, tick);
        const pageSize = wide ? 2 : 3;
        const offset = all.length > pageSize ? (Math.max(0, Math.round(cap.calendarOffset ?? 0)) * pageSize) % all.length : 0;
        const shown = all.slice(offset, offset + pageSize);
        const paperColor = personal.palette === 'ink' ? '#FFF5F7' : '#FAF8F2';
        const receiptInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink) ? s.ink : '#16181D';
        add('circle', 266, 10, 7, 7, '#22C55E');
        rect(18, 18, 264, 16, '#07080B', 8);
        line(28, 24, 272, 24, '#CBD5E1', 2);
        const botY = wide ? 140 : 284;
        const crestY = botY - 9;
        let dPath = 'M 28 25 L 272 25 L 272 ' + crestY;
        for (let i = 12; i >= 1; i--) {
            const xPeak = 28 + (244 * (i - 0.5)) / 12;
            const xNext = 28 + (244 * (i - 1)) / 12;
            dPath += ' L ' + xPeak.toFixed(1) + ' ' + botY + ' L ' + xNext.toFixed(1) + ' ' + crestY;
        }
        dPath += ' Z';
        const slip = add('path', 0, 0, 300, s.height, paperColor);
        slip.path = dPath;
        slip.shadowBlur = 10; slip.shadowY = 5; slip.shadowColor = '#00000058';
        const shade = rect(28, 25, 244, 14, '#00000028', 0); shade.end = '#00000000';
        if (!shown.length) {
            text('今日无待办事项', 44, wide ? 56 : 96, 22, receiptInk, 212, 'center', 800);
        } else {
            shown.forEach((ev, idx) => {
                const ry = wide ? (44 + idx * 34) : (48 + idx * 48);
                text(ev.allDay ? '全天' : timeText(ev.start), 42, ry, 19, idx === 0 ? s.accent : receiptInk, 68, 'left', 800);
                text(ev.title, 114, ry, 19, receiptInk, 144, 'right', 800);
            });
        }
        if (!wide) {
            line(42, 198, 258, 198, receiptInk, 1.2).opacity = 0.25;
            const widths: number[] = [4, 2, 5, 2, 3, 6, 2, 4, 3, 2, 5, 3, 2, 4, 3, 2, 6, 3, 2, 4];
            let bx = 44;
            widths.forEach((bw, bi) => {
                if (bi % 2 === 0 && bx + bw <= 256) rect(bx, 214, bw, 36, receiptInk, 0.5);
                bx += bw + 3.8;
            });
        }
        return s;
    }
    if (id === 'course-bento') {
        s.height = wide ? 150 : 300;
        const upcoming = courseInstances(cap, tick).filter(e => e.end > tick);
        const cur = upcoming[0];
        const darkMode = templateContrastInk(s.background) === '#FFFFFF';
        const hasCustomInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
        const timeBg = darkMode ? '#1C2230' : '#FFFFFF';
        const timeInk = hasCustomInk ? s.ink : (darkMode ? '#F8FAFC' : '#14161D');
        const roomInk = templateContrastInk(s.accent);
        const mainBg = hasCustomInk ? s.ink : (personal.palette === 'cream' ? s.accent : (personal.palette === 'cobalt' ? '#FFFFFF' : '#14161F'));
        const mainInk = hasCustomInk ? templateContrastInk(s.ink) : (personal.palette === 'cream' ? roomInk : (personal.palette === 'cobalt' ? '#064E3B' : '#FFFFFF'));
        if (wide) {
            rect(12, 12, 98, 72, timeBg, 20);
            text(cur ? timeText(cur.start) : hh + ':' + mm, 18, 30, 28, timeInk, 86, 'center', 800).font = 'digits';
            rect(12, 92, 98, 46, s.accent, 18);
            text(cur?.location || '自习', 18, 104, 19, roomInk, 86, 'center', 800);
            rect(118, 12, 170, 126, mainBg, 22);
            text(shortWeek, 134, 24, 17, mainInk, 90, 'left', 700).opacity = 0.82;
            const cn = text(cur ? cur.title : ((cap.courses ?? []).length ? '今日课已修完' : '轻点导入课表'), 134, 62, 21, mainInk, 138, 'left', 800); cn.lines = 2; cn.h = 56;
        } else {
            rect(16, 16, 158, 92, timeBg, 24);
            text(cur ? timeText(cur.start) : hh + ':' + mm, 24, 38, 42, timeInk, 142, 'center', 900).font = 'digits';
            rect(184, 16, 100, 92, s.accent, 24);
            text(cur?.location || '自习', 192, 46, 22, roomInk, 84, 'center', 800);
            rect(16, 118, 268, 166, mainBg, 28);
            text(cur && cur.start <= tick ? '正在上课' : shortWeek, 34, 138, 19, mainInk, 140, 'left', 700).opacity = 0.85;
            const cn = text(cur ? cur.title : ((cap.courses ?? []).length ? '今日课程已完成' : '轻点添加课表'), 34, 188, 28, mainInk, 232, 'left', 800); cn.lines = 2; cn.h = 74;
        }
        return s;
    }
    if (id === 'anniversary-zine') {
        s.height = wide ? 150 : 300;
        const daysStr = left === null ? '—' : String(Math.abs(left));
        const labelStr = (cap.title ?? '').trim() || '纪念日';
        const subject = photo?.depthEnabled && !!photo.depthForeground;
        const subjectMode = subject && personal.photoMode !== 'photo';
        if (photo) {
            const frame = portraitPhotoFrame(card, photo);
            if (subjectMode) {
                const fg = image(photo.depthForeground, frame.x, frame.y, frame.w, frame.h, personal.depth ? 3 : 1);
                if (fg) fg.fit = 'contain';
            } else {
                image(photo.src, frame.x, frame.y, frame.w, frame.h, 1);
                if (subject && personal.depth) {
                    const box = templateSubjectBox(photo, frame);
                    const fg = image(photo.depthForeground, box.x, box.y, box.w, box.h, 3);
                    if (fg) fg.fit = 'contain';
                }
            }
        }
        const numMark = text(daysStr, wide ? 16 : 14, wide ? 16 : 14, wide ? 78 : 112, personal.clockInk || s.ink, wide ? 152 : 272, wide ? 'left' : 'center', 900);
        numMark.font = 'digits'; numMark.layer = 2;
        const pillBg = s.accent;
        const pillInk = templateContrastInk(pillBg);
        const pillY = wide ? 102 : 238;
        const pillRect = rect(18, pillY, wide ? 136 : 168, 40, pillBg, 20); pillRect.layer = 2;
        const capMark = text(labelStr, 32, pillY + 9, 19, pillInk, wide ? 108 : 140, 'left', 800); capMark.layer = 2;
        if (!photo) {
            const hint = text('轻点选图抠像', wide ? 168 : 44, wide ? 62 : 164, 19, s.ink, wide ? 116 : 212, 'center', 700);
            hint.opacity = 0.72; hint.layer = 2;
        }
        return s;
    }
    if (ADAPTIVE_ALBUM_IDS.includes(id)) {
        s.height = wide ? 150 : 300;
        const items = albumLibrary(cap);
        const album = activeAlbum(cap, tick);
        const cover = album.cover, fluid = album.background;
        const curIdx = Math.max(0, items.findIndex(a => a.id === album.id));
        const nextAlbum = items.length > 1 ? items[(curIdx + 1) % items.length] : album;
        const trackNo = ('0' + (curIdx + 1)).slice(-2);
        const scheme = deriveAlbumScheme(album.tint || cap.readingTint || '#2855BC');
        const title = album.title || (cover ? '精选唱片' : '轻点选择封面');
        const artist = album.artist || (cover ? '本地典藏' : '音乐专辑');

        const hasCustomPaper = /^#[0-9A-Fa-f]{6}$/.test(card.paper);
        const hasCustomInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
        if (id === 'album-halo') {
            if (personal.palette === '' && !hasCustomPaper && fluid) image(fluid, 0, 0, 300, s.height, 0);
            const sz = wide ? 122 : 252, cx = (300 - sz) / 2, cy = (s.height - sz) / 2, rad = wide ? 20 : 28;
            if (cover) image(cover, cx, cy, sz, sz, 1, rad);
            else {
                rect(cx, cy, sz, sz, scheme.posterBg, rad);
                text('选择封面', cx + 12, cy + sz / 2 - 12, 20, scheme.posterInk, sz - 24, 'center', 800).layer = 2;
            }
            return s;
        }
        if (id === 'album-mat') {
            const useFluid = personal.palette === '' && !hasCustomPaper && !!fluid;
            if (useFluid) {
                image(fluid, 0, 0, 300, s.height, 0);
                rect(0, 0, 300, s.height, '#080B1258', 0);
            }
            const mainInk = hasCustomInk ? s.ink : (useFluid ? '#FFFFFF' : templateContrastInk(s.background));
            const subInk = hasCustomInk ? s.ink : (useFluid ? scheme.darkSub : (templateContrastInk(s.background) === '#FFFFFF' ? scheme.darkSub : scheme.lightSub));
            if (wide) {
                if (cover) image(cover, 14, 14, 122, 122, 1, 20);
                else rect(14, 14, 122, 122, scheme.posterBg, 20);
                const mt = text(title, 150, 38, 22, mainInk, 136, 'left', 800); mt.lines = 2; mt.h = 54; mt.layer = 2;
                const ma = text(artist, 150, 98, 18, subInk, 136, 'left', 700); ma.layer = 2;
            } else {
                if (cover) image(cover, 24, 20, 192, 192, 1, 24);
                else rect(24, 20, 192, 192, scheme.posterBg, 24);
                const mt = text(title, 24, 224, 23, mainInk, 252, 'left', 800); mt.layer = 2;
                const ma = text(artist, 24, 258, 18, subInk, 252, 'left', 700); ma.layer = 2;
            }
            return s;
        }
        if (id === 'album-fullbleed') {
            const useFluid = personal.palette === '' && !hasCustomPaper && !!fluid;
            const pillBg = hasCustomPaper ? s.background : (personal.palette === 'cream' ? scheme.lightSurface : personal.palette === 'ink' ? scheme.darkSurface : personal.palette === 'cobalt' ? scheme.accentBg : scheme.posterBg);
            const pillInk = hasCustomInk ? s.ink : templateContrastInk(pillBg);
            if (wide) {
                if (useFluid) image(fluid, 0, 0, 300, 150, 0);
                if (cover) image(cover, 0, 0, 150, 150, 1, 0);
                else rect(0, 0, 150, 150, s.accent, 0);
                const pr = rect(132, 92, 154, 42, pillBg, 21); pr.layer = 2;
                const pt = text(title, 146, 102, 19, pillInk, 126, 'left', 800); pt.layer = 2;
            } else {
                if (cover) image(cover, 0, 0, 300, 300, 1, 0);
                else rect(0, 0, 300, 300, s.accent, 0);
                const pr = rect(18, 236, 216, 46, pillBg, 23); pr.layer = 2;
                const pt = text(title, 34, 248, 20, pillInk, 184, 'left', 800); pt.layer = 2;
            }
            return s;
        }
        if (id === 'album-bento') {
            const useDark = templateContrastInk(s.background) === '#FFFFFF';
            const cardBg = useDark ? scheme.darkCard : scheme.lightCard;
            const cardInk = hasCustomInk ? s.ink : templateContrastInk(cardBg);
            const badgeBg = s.accent, badgeInk = templateContrastInk(badgeBg);
            if (wide) {
                if (cover) image(cover, 12, 12, 126, 126, 1, 22);
                else rect(12, 12, 126, 126, badgeBg, 22);
                rect(148, 12, 140, 52, badgeBg, 18);
                text(trackNo, 160, 24, 26, badgeInk, 44, 'left', 900).font = 'digits';
                text(artist, 206, 27, 18, badgeInk, 72, 'right', 700);
                rect(148, 72, 140, 66, cardBg, 18);
                text(title, 160, 93, 20, cardInk, 116, 'left', 800);
            } else {
                if (cover) image(cover, 14, 14, 192, 192, 1, 26);
                else rect(14, 14, 192, 192, badgeBg, 26);
                rect(216, 14, 70, 192, badgeBg, 24);
                text(trackNo, 224, 30, 34, badgeInk, 54, 'center', 900).font = 'digits';
                add('circle', 244, 174, 14, 14, badgeInk);
                rect(14, 216, 272, 70, cardBg, 24);
                text(title, 30, 238, 21, cardInk, 152, 'left', 800);
                text(artist, 188, 240, 18, useDark ? scheme.darkSub : scheme.lightSub, 82, 'right', 700);
            }
            return s;
        }
        if (id === 'album-swiss') {
            if (wide) {
                text(artist, 18, 18, 19, s.ink, 142, 'left', 800);
                const st = text(title, 18, 76, 22, s.ink, 142, 'left', 900); st.lines = 2; st.h = 56;
                if (cover) image(cover, 168, 16, 118, 118, 1, 14);
                else rect(168, 16, 118, 118, s.accent, 14);
            } else {
                text(artist, 20, 18, 18, s.ink, 90, 'left', 800);
                if (cover) image(cover, 116, 18, 166, 166, 1, 16);
                else rect(116, 18, 166, 166, s.accent, 16);
                const st = text(title, 20, 206, 28, s.ink, 260, 'left', 900); st.lines = 2; st.h = 72;
            }
            return s;
        }
        if (id === 'album-masthead') {
            /* Per user feedback: pure editorial masthead + overlapping cover, NO artist pill! */
            if (wide) {
                const mh = text(title, 18, 18, 34, s.ink, 138, 'left', 900); mh.lines = 3; mh.h = 114;
                if (cover) image(cover, 164, 14, 122, 122, 1, 20);
                else rect(164, 14, 122, 122, s.accent, 20);
            } else {
                const mh = text(title, 20, 18, 44, s.ink, 260, 'left', 900); mh.lines = 2; mh.h = 106;
                if (cover) image(cover, 104, 108, 180, 180, 1, 24);
                else rect(104, 108, 180, 180, s.accent, 24);
            }
            return s;
        }
        if (id === 'album-crate') {
            const pillInk = templateContrastInk(s.accent);
            if (wide) {
                if (nextAlbum.cover) {
                    const back = image(nextAlbum.cover, 38, 22, 104, 104, 1, 18);
                    if (back) back.angle = 8;
                } else {
                    const br = rect(38, 22, 104, 104, scheme.posterBg, 18); br.angle = 8;
                }
                if (cover) image(cover, 14, 16, 118, 118, 1, 20);
                else rect(14, 16, 118, 118, s.accent, 20);
                rect(158, 20, 52, 34, s.accent, 17);
                text(trackNo, 164, 26, 20, pillInk, 40, 'center', 900).font = 'digits';
                const ct = text(title, 158, 76, 21, s.ink, 128, 'left', 800); ct.lines = 2; ct.h = 54;
            } else {
                if (nextAlbum.cover) {
                    const back = image(nextAlbum.cover, 78, 22, 176, 176, 1, 22);
                    if (back) back.angle = 8;
                } else {
                    const br = rect(78, 22, 176, 176, scheme.posterBg, 22); br.angle = 8;
                }
                if (cover) image(cover, 22, 26, 190, 190, 1, 24);
                else rect(22, 26, 190, 190, s.accent, 24);
                text(title, 22, 240, 22, s.ink, 194, 'left', 800);
                rect(226, 234, 52, 36, s.accent, 18);
                text(trackNo, 232, 241, 20, pillInk, 40, 'center', 900).font = 'digits';
            }
            return s;
        }
    }

    if (id === 'dial') {
        const a = rect(87, 9, 126, 282, '#6797F0', 33);
        a.end = '#E782BA';
        a.angle = minute * 6;
        a.opacity = .82;
        const b = rect(78, 36, 144, 228, '#F0DD75', 33);
        b.end = '#7DD4C8';
        b.angle = (hour % 12) * 30 + minute / 2;
        b.opacity = .76;
        if (personal.palette === 'cobalt') {
            a.color = '#638ED9';
            a.end = '#9483C9';
            b.color = '#B9E3E5';
            b.end = '#63BDC9';
        }
        else if (personal.palette === 'cream') {
            a.color = '#DB8D9E';
            a.end = '#DFA578';
            b.color = '#F6E49F';
            b.end = '#D9BA91';
        }
        else if (personal.palette === 'ink') {
            a.color = '#AA8CE0';
            a.end = '#DC8BB8';
            b.color = '#E2BEDD';
            b.end = '#949FDA';
        }
        const handInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink) ? s.ink : (personal.palette === 'cream' ? '#2E2620' : '#FFFAF0');
        const hand = (deg: number, len: number, width: number): void => { const rad = deg * Math.PI / 180; line(150 - Math.sin(rad) * 7, 150 + Math.cos(rad) * 7, 150 + Math.sin(rad) * len, 150 - Math.cos(rad) * len, handInk, width); };
        hand((hour % 12) * 30 + minute / 2, 65, 7);
        hand(minute * 6, 99, 3.6);
        add('circle', 146, 146, 8, 8, handInk);
    }
    else if (id === 'standby') {
        text(hh + ':' + mm, 16, 104, 82, s.ink, 268, 'center', 200);
        date();
    }
    else if (id === 'clock-bezel') {
        const mins: number = [15, 25, 45].includes(cap.bezelMinutes ?? 25) ? (cap.bezelMinutes ?? 25) : 25;
        const prog: number = Number.isFinite(cap.bezelProgress) ? Math.max(0, Math.min(1, cap.bezelProgress!)) : 0.64;
        const laps: number[] = Array.isArray(cap.bezelLaps) ? cap.bezelLaps.filter((v: number): boolean => Number.isFinite(v) && v > 0 && v < 1) : [0.28];
        const activeDeg: number = prog * 360;
        const lightDial: boolean = personal.palette === 'cream';
        const glow = rect(28, 28, 244, 244, s.accent + (lightDial ? '12' : '1C'), 122);
        glow.end = s.background + '00';
        glow.radial = true;
        for (let i = 1; i < 60; i++) {
            const deg: number = i * 6, rad: number = deg * Math.PI / 180, major: boolean = i % 5 === 0;
            const passed: boolean = prog > 0 && deg <= activeDeg + 0.1;
            const rIn: number = major ? 117 : 124;
            const tk = line(150 + Math.sin(rad) * rIn, 150 - Math.cos(rad) * rIn, 150 + Math.sin(rad) * 135, 150 - Math.cos(rad) * 135, passed ? s.accent : s.ink, major ? 2.8 : 1.35);
            tk.opacity = passed ? (major ? 1 : 0.82) : (major ? 0.76 : 0.24);
        }
        const idxTri = add('path', 0, 0, 300, 300, s.accent);
        idxTri.path = 'M 150 27.5 L 143.5 14.5 L 156.5 14.5 Z';
        arc(150, 150, 103, 0, 360, s.ink, 3.6).opacity = 0.12;
        if (prog > 0.005) {
            arc(150, 150, 103, -90, Math.min(359.9, activeDeg), s.accent, 4.6);
        }
        laps.forEach((lp: number) => {
            const lRad: number = lp * Math.PI * 2;
            const lx: number = 150 + Math.sin(lRad) * 103, ly: number = 150 - Math.cos(lRad) * 103;
            add('circle', lx - 5.2, ly - 5.2, 10.4, 10.4, s.ink);
            add('circle', lx - 2.4, ly - 2.4, 4.8, 4.8, s.background);
        });
        const tRad: number = activeDeg * Math.PI / 180;
        const tx: number = 150 + Math.sin(tRad) * 103, ty: number = 150 - Math.cos(tRad) * 103;
        add('circle', tx - 6.8, ty - 6.8, 13.6, 13.6, s.accent);
        add('circle', tx - 2.8, ty - 2.8, 5.6, 5.6, s.background);
        const elapsedSec: number = Math.round(mins * 60 * prog);
        const readout: string = ('0' + Math.floor(elapsedSec / 60)).slice(-2) + ':' + ('0' + (elapsedSec % 60)).slice(-2);
        text(readout, 34, 112, 62, s.ink, 232, 'center', 500);
    }
    else if (id === 'clock-duo') {
        const lightDial = personal.palette === 'cream';
        const bloom = rect(10, 120, 280, 180, s.accent + (lightDial ? '18' : '26'), 0);
        bloom.end = s.background + '00'; bloom.radial = true; bloom.fx = 0.52; bloom.fy = 0.62;
        drawNumeralsDuoPair(s, hh, 35, 24, 108, 114, 14, s.ink, s.background, true, lightDial ? '' : s.ink + '38');
        drawNumeralsDuoPair(s, mm, 35, 162, 108, 114, 14, s.accent, s.background, false, lightDial ? '#00000020' : s.accent + '48');
    }
    else if (id === 'clock-solar') {
        const lightDial = personal.palette === 'cream', dialInk = personal.palette === '' ? '#F6F1E7' : s.ink;
        const solarRad = (dayP * 2 + 1) * Math.PI, sx = 150 + Math.sin(solarRad) * 80, sy = 150 - Math.cos(solarRad) * 80;
        const fx = Math.max(0.14, Math.min(0.86, sx / 300)), fy = Math.max(0.14, Math.min(0.86, sy / 300));
        if (personal.palette === '') {
            const skyCore = hour >= 5 && hour < 8 ? '#E28463' : hour >= 8 && hour < 17 ? '#48A1DC' : hour >= 17 && hour < 20 ? '#E06E44' : '#213D72';
            const skyEdge = hour >= 5 && hour < 8 ? '#131A35' : hour >= 8 && hour < 17 ? '#0B2140' : hour >= 17 && hour < 20 ? '#13142C' : '#070C18';
            const sky = rect(0, 0, 300, 300, skyCore, 0); sky.end = skyEdge; sky.radial = true; sky.fx = fx; sky.fy = fy;
        }
        else {
            const glow = rect(0, 0, 300, 300, s.accent + (lightDial ? '2E' : '3D'), 0);
            glow.end = s.background + '00'; glow.radial = true; glow.fx = fx; glow.fy = fy;
        }
        for (let i = 0; i < 120; i++) {
            const a = i * Math.PI / 60, major = i % 10 === 0, mid = i % 2 === 0, inner = 133 - (major ? 9 : mid ? 5 : 2.5);
            const tk = line(150 + Math.sin(a) * inner, 150 - Math.cos(a) * inner, 150 + Math.sin(a) * 133, 150 - Math.cos(a) * 133, dialInk, major ? 1.5 : mid ? .8 : .45);
            tk.opacity = major ? .88 : mid ? .42 : .2;
        }
        add('circle', 70, 70, 160, 160, lightDial ? '#2A3038' : '#060B14').opacity = lightDial ? .08 : .44;
        arc(150, 150, 80, 0, 360, dialInk, .8).opacity = .22;
        arc(150, 150, 80, 180, 180, s.accent, 1.8).opacity = .78;
        line(72, 150, 228, 150, dialInk, .6).opacity = .24;
        text(hour >= 5 && hour < 8 ? '破晓' : hour >= 8 && hour < 17 ? '白昼' : hour >= 17 && hour < 20 ? '暮色' : '星夜', 105, 92, 11.5, s.accent, 90, 'center', 600).opacity = .92;
        rect(104, 174, 92, 30, lightDial ? '#2A3038' : '#050912', 15).opacity = lightDial ? .08 : .48;
        text(hh + ':' + mm, 106, 180, 17.5, dialInk, 88, 'center', 600);
        const halo = rect(sx - 20, sy - 20, 40, 40, s.accent + '88', 20); halo.end = s.accent + '00'; halo.radial = true;
        add('circle', sx - 8, sy - 8, 16, 16, s.accent).opacity = .44;
        const sunCore = add('circle', sx - 4.8, sy - 4.8, 9.6, 9.6, '#FFFDF5'); sunCore.shadowBlur = 8; sunCore.shadowColor = s.accent;
        drawAppleWatchHands(s, 150, 150, hour, minute, lightDial ? '#2D333B' : '#E3E6EC', lightDial ? '#FAF6EE' : '#FFFFFF', s.accent, .96);
    }
    else if (id === 'clock-california') {
        const lightDial = personal.palette === 'cream';
        const sunray = rect(0, 0, 300, 300, lightDial ? '#FFFFFF70' : s.ink + '18', 0);
        sunray.end = s.background + '00'; sunray.radial = true;
        arc(150, 150, 132, 0, 360, s.ink, .7).opacity = .34;
        arc(150, 150, 124, 0, 360, s.ink, .6).opacity = .22;
        for (let i = 0; i < 60; i++) {
            const a = i * Math.PI / 30, major = i % 5 === 0;
            line(150 + Math.sin(a) * 124, 150 - Math.cos(a) * 124, 150 + Math.sin(a) * 132, 150 - Math.cos(a) * 132, s.ink, major ? 1.5 : .55).opacity = major ? .82 : .32;
        }
        const tri = add('path', 0, 0, 300, 300, s.accent);
        tri.path = 'M 142.5 41 L 157.5 41 Q 160.5 41 159 43.8 L 151.6 57.5 Q 150 60.4 148.4 57.5 L 141 43.8 Q 139.5 41 142.5 41 Z';
        tri.shadowBlur = 3; tri.shadowY = 1; tri.shadowColor = '#00000040';
        [[1, 'I'], [2, 'II'], [10, 'X'], [11, 'XI']].forEach((pair) => {
            const idx = pair[0] as number, lbl = pair[1] as string, a = idx * Math.PI / 6;
            const rMark = text(lbl, 150 + Math.sin(a) * 96 - 18, 150 - Math.cos(a) * 96 - 11, 19, s.ink, 36, 'center', 600);
            rMark.font = 'serif';
        });
        [[4, '4'], [5, '5'], [7, '7'], [8, '8']].forEach((pair) => {
            const idx = pair[0] as number, lbl = pair[1] as string, a = idx * Math.PI / 6;
            text(lbl, 150 + Math.sin(a) * 96 - 18, 150 - Math.cos(a) * 96 - 11, 19, s.ink, 36, 'center', 600);
        });
        const b3 = rect(236, 147.2, 20, 5.6, s.ink, 2.8); b3.shadowBlur = 2; b3.shadowY = 1; b3.shadowColor = '#00000038';
        const b9 = rect(44, 147.2, 20, 5.6, s.ink, 2.8); b9.shadowBlur = 2; b9.shadowY = 1; b9.shadowColor = '#00000038';
        const b6 = rect(147.2, 237, 5.6, 19, s.ink, 2.8); b6.shadowBlur = 2; b6.shadowY = 1; b6.shadowColor = '#00000038';
        text(shortWeek, 115, 86, 11.5, s.ink, 70, 'center', 500).opacity = .62;
        rect(135, 188, 30, 22, lightDial ? '#DDD4C3' : '#0B1019', 4.5);
        const winRim = rect(135.5, 188.5, 29, 21, s.ink, 4.5); winRim.stroke = .8; winRim.opacity = .28;
        text(String(day), 135, 192, 13, s.accent, 30, 'center', 700);
        drawAppleWatchHands(s, 150, 150, hour, minute, lightDial ? '#2F2A24' : '#DDD6C7', lightDial ? '#FAF5E8' : '#FAF3E3', s.accent, .95);
    }
    else if (id === 'flip') {
        const digitInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink) ? s.ink : '#F0EEE5';
        [hh, mm].forEach((v, i) => { const x = 15 + i * 141; rect(x, 54, 128, 190, '#30322F', 12).end = '#212320'; text(v, x, 80, 100, digitInk, 128, 'center', 800).font = 'digits'; line(x, 149, x + 128, 149, '#121412', 2); });
        date();
    }
    else if (id === 'portrait' || id === 'portrait-magazine') {
        s.height=300*card.h/card.w;
        const subject=photo?.depthEnabled&&!!photo.depthForeground,subjectMode=subject&&personal.photoMode!=='photo',safeDepth=photoClockDepthAllowed(card);
        const pos=personal.clockPosition??'top',clock=photoClockLayout(300,s.height,pos,id),ink=personal.clockInk||(id==='portrait-magazine'&&photo&&!subjectMode?'#FFFFFF':s.ink);
        if(photo){
          const frame=portraitPhotoFrame(card,photo);
          if(subjectMode){const fg=image(photo.depthForeground,frame.x,frame.y,frame.w,frame.h,safeDepth?3:1);if(fg)fg.fit='contain';}
          else{
            image(photo.src,frame.x,frame.y,frame.w,frame.h);
            if(id==='portrait-magazine'&&ink==='#FFFFFF'){
              const scrimH=Math.min(108,s.height*.38);
              if(pos.startsWith('bottom')){const sc=rect(0,Math.max(0,s.height-scrimH),300,scrimH,'#06090F00');sc.end='#06090F58';sc.layer=2;}
              else{const sc=rect(0,0,300,scrimH,'#06090F4E');sc.end='#06090F00';sc.layer=2;}
            }
            if(subject&&personal.depth){const box=templateSubjectBox(photo,frame);const fg=image(photo.depthForeground,box.x,box.y,box.w,box.h,safeDepth?3:1);if(fg)fg.fit='contain';}
          }
        }else if(id==='portrait-magazine'){
          const a1=rect(0,0,300,s.height,'#2B5B8C',0);a1.end=s.background+'00';a1.radial=true;a1.fx=.28;a1.fy=.24;
          const a2=rect(0,0,300,s.height,s.accent+'90',0);a2.end=s.background+'00';a2.radial=true;a2.fx=.74;a2.fy=.72;
          const hint=text('轻点选图 · 杂志景深',24,Math.min(228,Math.max(2,s.height-26)),Math.min(14,Math.max(10,s.height*.14)),s.ink,252,'center',500);hint.opacity=.76;
        }else text('选择你的照片',24,Math.min(174,s.height-28),22,s.ink,252,'center');
        const mag=id==='portrait-magazine',cFont=mag?'sans-serif':'digits',cWeight=mag?700:800;
        if(mag&&!clock.stacked&&!pos.startsWith('bottom')&&s.height>=140){
          const issue=text(month+'月'+day+'日 · '+week,18,Math.max(4,clock.y-16),11.5,ink,264,'center',600);issue.layer=2;issue.opacity=.92;
          if(photo){issue.shadowBlur=8;issue.shadowY=1.5;issue.shadowColor='#00000048';}
        }
        if(clock.stacked){
          const hourMark=text(hh,clock.x,clock.y,clock.size,ink,clock.w,'center',cWeight);hourMark.layer=2;hourMark.font=cFont;
          const minuteMark=text(mm,clock.x,clock.y+clock.size*1.04,clock.size,ink,clock.w,'center',cWeight);minuteMark.layer=2;minuteMark.font=cFont;
          if(mag&&photo){hourMark.shadowBlur=12;hourMark.shadowY=2;hourMark.shadowColor='#00000048';minuteMark.shadowBlur=12;minuteMark.shadowY=2;minuteMark.shadowColor='#00000048';}
        }
        else{
          const t=text(hh+':'+mm,clock.x,clock.y,clock.size,ink,clock.w,'center',cWeight);t.layer=2;t.font=cFont;
          if(mag&&photo){t.shadowBlur=12;t.shadowY=2;t.shadowColor='#00000048';}
        }
    }
    else if (id === 'anniversary-photo') {
        if (photo) {
            const frame = portraitPhotoFrame(card, photo);
            const subject = photo.depthEnabled && !!photo.depthForeground;
            if (subject && personal.photoMode !== 'photo') {
                const fg = image(photo.depthForeground, frame.x, frame.y, frame.w, frame.h, 3);
                if (fg) fg.fit = 'contain';
            } else {
                image(photo.src, frame.x, frame.y, frame.w, frame.h, 1);
                if (subject && personal.depth) {
                    const box = templateSubjectBox(photo, frame);
                    const fg = image(photo.depthForeground, box.x, box.y, box.w, box.h, 3);
                    if (fg) fg.fit = 'contain';
                }
            }
        } else {
            text('选择你的照片', 24, 110, 22, s.ink, 252, 'center');
        }
        const bar = rect(0, 211, 300, 89, s.background); bar.layer = 2;
        const tl = text(cap.title || '纪念日', 20, 236, 17, s.ink, 126); tl.layer = 2;
        const dn = text(left === null ? '—' : String(Math.abs(left)), 156, 223, 48, s.ink, 104, 'right', 700); dn.font = 'digits'; dn.layer = 2;
        const du = text(left !== null && left > 0 ? '天后' : '天', 268, 260, 12); du.layer = 2;
    }
    else if (id.startsWith('date-')) {
        if (id === 'date-poster') {
            text(String(year), 24, 20, 13);
            text(month + '月', 210, 20, 13, s.ink, 66, 'right');
            text(String(day), 21, 45, 204, s.ink, 180, 'left', 800).font = 'digits';
            week.split('').forEach((letter, index) => { text(letter, 230, 100 + index * 31, 21, s.ink, 40, 'center'); });
        }
        else if (id === 'date-paper') {
            text(year + ' · ' + month + '月', 24, 22, 15);
            text(String(day), 22, 61, 148, s.ink, 230).font = 'serif';
            line(24, 231, 276, 231, s.ink, .5);
            date();
        }
        else {
            text(String(day), 24, 20, 127, s.ink, 105, 'left', 800).font = 'digits';
            text(month + '月', 135, 60, 29);
            text(week, 136, 102, 15);
            const start = new Date(now);
            start.setDate(day - now.getDay());
            for (let i = 0; i < 7; i++) {
                const d = new Date(start);
                d.setDate(start.getDate() + i);
                const x = 20 + i * 38;
                if (i === now.getDay())
                    rect(x, 207, 32, 70, s.accent, 16);
                text(['日', '一', '二', '三', '四', '五', '六'][i], x, 217, 12, i === now.getDay() ? templateContrastInk(s.accent) : s.ink, 32, 'center');
                text(String(d.getDate()), x, 247, 17, i === now.getDay() ? templateContrastInk(s.accent) : s.ink, 32, 'center');
            }
        }
    }
    else if (id.startsWith('calendar-')) {
        text(month + '月', 24, 17, id === 'calendar-ledger' ? 38 : 25).font = id === 'calendar-ledger' ? 'serif' : 'sans-serif';
        text(String(year), 220, 24, 13, s.ink, 56, 'right');
        if (id === 'calendar-week') {
            text(month + '月' + day + '日', 24, 94, 42);
            for (let i = 0; i < 7; i++) {
                const x = 20 + i * 38, d = new Date(now);
                d.setDate(day - now.getDay() + i);
                if (i === now.getDay())
                    rect(x, 189, 32, 68, s.accent, 16);
                text(['日', '一', '二', '三', '四', '五', '六'][i], x, 199, 12, i === now.getDay() ? templateContrastInk(s.accent) : s.ink, 32, 'center');
                text(String(d.getDate()), x, 229, 17, i === now.getDay() ? templateContrastInk(s.accent) : s.ink, 32, 'center');
            }
        }
        else
            monthGrid();
    }
    else if (id === 'anniversary-ritual') {
        const ritualTitle: string = (cap.title ?? '').trim() || '晨间手冲';
        const todayKey: string = year + '-' + ('0' + month).slice(-2) + '-' + ('0' + day).slice(-2);
        const dates: string[] = Array.isArray(cap.ritualDates) ? cap.ritualDates.filter((d: string): boolean => validDay(d)) : [];
        const stampedToday: boolean = dates.includes(todayKey);
        const validStart: boolean = !!(cap.date && validDay(cap.date));
        const dotStates: boolean[] = [];
        let doneCount: number = 0;
        const baseUtc: number = Date.UTC(year, month - 1, day);
        for (let i = 0; i < 14; i++) {
            const cd = new Date(baseUtc - (13 - i) * 86400000);
            const cKey: string = cd.getUTCFullYear() + '-' + ('0' + (cd.getUTCMonth() + 1)).slice(-2) + '-' + ('0' + cd.getUTCDate()).slice(-2);
            const done: boolean = i === 13 ? stampedToday : (dates.includes(cKey) || (validStart && cKey >= cap.date! && cKey < todayKey));
            dotStates.push(done);
            if (done) doneCount++;
        }
        const n: string = !validStart && dates.length === 0
            ? '—'
            : String(Math.max(doneCount, (validStart ? Math.max(0, -(left ?? 0)) : 0) + (stampedToday ? 1 : 0)));
        text(ritualTitle, 24, 22, 26, s.ink, 252, 'left', 700);
        const numSize: number = n.length >= 4 ? 98 : n.length === 3 ? 118 : 142;
        text(n, 20, 56, numSize, s.ink, 260, 'left', 800).font = 'digits';
        const pitch: number = 230 / 6;
        for (let i = 0; i < 14; i++) {
            const dx: number = 24 + (i % 7) * pitch;
            const dy: number = 208 + Math.floor(i / 7) * 38;
            if (i === 13) {
                if (stampedToday) {
                    add('circle', dx, dy, 22, 22, s.accent);
                } else {
                    arc(dx + 11, dy + 11, 9.2, 0, 360, s.accent, 3.6);
                }
            } else if (dotStates[i]) {
                add('circle', dx, dy, 22, 22, s.ink);
            } else {
                add('circle', dx, dy, 22, 22, s.ink).opacity = 0.14;
            }
        }
    }
    else if (id.startsWith('countdown-') || id === 'anniversary-type') {
        const n = left === null ? '—' : String(Math.abs(left)), title = cap.title || (id === 'anniversary-type' ? '纪念日' : '倒计时');
        if (id === 'countdown-orbit') {
            arc(150, 147, 115, 135, 270, s.ink, 2).opacity = .2;
            const total = cap.seed && validDay(cap.seed) && cap.date && validDay(cap.date) ? daysLeftOf(cap.date, new Date(cap.seed + 'T12:00:00').getTime()) : 30, p = left === null ? 0 : 1 - Math.max(0, left) / Math.max(1, total);
            arc(150, 147, 115, 135, Math.max(0, Math.min(1, p)) * 270, s.accent, 3);
            text(title, 78, 61, 16, s.ink, 144, 'center');
            text(n, 53, 100, 78, s.ink, 194, 'center', 800).font = 'digits';
            text(left===null?'天':left<0?'天前':left===0?'就是今天':'天后', 80, 210, 16, s.ink, 140, 'center');
            text(left===null?'设置目标日期':cap.date??'', 40, 270, 12, s.ink, 220, 'center');
        }
        else {
            const heading=text(title, 24, 21, 18);heading.lines=2;heading.h=46;
            text(n, 24, 87, n.length > 3 ? 104 : 132, s.ink, 252, 'left', 800).font = 'digits';
            text(left===null?'天':id==='anniversary-type'?(left>0?'天后':'天'):left<0?'天前':left===0?'就是今天':'天后', 24, 249, 17);
            text(left===null?'设置日期':cap.date??'', 127, 274, 11, s.ink, 150, 'right');
            if (id === 'countdown-paper')
                line(24, 69, 276, 69, s.ink, .4);
        }
    }
    else if (id.startsWith('day-')) {
        const p = Math.floor(dayP * 100);
        if (id === 'day-rings') {
            const weekIdx = (now.getDay() + 6) % 7, pWeek = Math.max(0, Math.min(1, (weekIdx + dayP) / 7));
            const daysInM = new Date(year, month, 0).getDate(), pMonth = Math.max(0, Math.min(1, (day - 1 + dayP) / Math.max(1, daysInM)));
            const c1 = personal.palette === '' ? '#FA114F' : s.accent;
            const c2 = personal.palette === 'cream' ? '#2E8B57' : personal.palette === 'cobalt' ? '#7FE8A2' : personal.palette === 'ink' ? '#9BE858' : '#A6FF00';
            const c3 = personal.palette === 'cream' ? '#247BA0' : personal.palette === 'cobalt' ? '#72DDF7' : personal.palette === 'ink' ? '#5CE1E6' : '#00F5EA';
            const bloom = rect(8, 10, 192, 192, c1 + (personal.palette === 'cream' ? '14' : '22'), 96);
            bloom.end = s.background + '00'; bloom.radial = true;
            const rings: [number, number, string][] = [[74, dayP, c1], [55, pWeek, c2], [36, pMonth, c3]];
            rings.forEach((entry) => {
                arc(104, 106, entry[0], 0, 360, entry[2], 15.5).opacity = personal.palette === 'cream' ? .14 : .2;
                const active = arc(104, 106, entry[0], -90, Math.max(4, entry[1] * 360), entry[2], 15.5);
                if (personal.palette !== 'cream') { active.shadowBlur = 5; active.shadowColor = entry[2] + '66'; }
            });
            text(shortWeek, 192, 34, 12.5, c1, 86, 'right', 600);
            text(hh + ':' + mm, 186, 54, 30, s.ink, 92, 'right', 700);
            text(month + '月' + day + '日', 192, 92, 11.5, s.ink, 86, 'right', 500).opacity = .56;
            line(22, 204, 278, 204, s.ink, .6).opacity = .12;
            const cols: [string, string, string][] = [['今日', p + '%', c1], ['本周', Math.floor(pWeek * 100) + '%', c2], ['本月', Math.floor(pMonth * 100) + '%', c3]];
            cols.forEach((col, idx) => {
                const bx = 22 + idx * 88;
                text(col[0], bx, 218, 11.5, s.ink, 78, 'left', 600).opacity = .66;
                text(col[1], bx, 240, 25, col[2], 82, 'left', 700);
            });
        }
        else if (id === 'day-dial') {
            for (let i = 0; i < 24; i++) {
                arc(150, 146, 103, i * 15 - 88, 11, s.ink, 12).opacity = .12;
                const f = Math.max(0, Math.min(1, dayP * 24 - i));
                if (f > 0)
                    arc(150, 146, 103, i * 15 - 88, f * 11, s.accent, 12);
            }
            text(p + '%', 35, 108, 65, s.ink, 230, 'center', 300);
            text('今天', 100, 177, 14, s.ink, 100, 'center');
        }
        else if (id === 'day-blocks') {
            text('一天', 24, 20);
            text(p + '%', 210, 20, 16, s.ink, 66, 'right');
            for (let i = 0; i < 24; i++) {
                const m = rect(24 + i % 6 * 43, 75 + Math.floor(i / 6) * 40, 33, 31, s.accent, 5);
                m.opacity = i < now.getHours() ? 1 : .15;
            }
            date();
        }
        else {
            text('今天', 24, 24, 18);
            text(p + '%', 24, 70, 98);
            rect(24, 213, 252, 10, s.ink, 5).opacity = .15;
            rect(24, 213, 252 * dayP, 10, s.accent, 5);
            ['00', '06', '12', '18', '24'].forEach((v, i) => { text(v, 24 + i * 59, 237, 11); });
        }
    }
    else if (id.startsWith('year-')) {
        const total=(Date.UTC(year+1,0,1)-Date.UTC(year,0,1))/86400000,passed=(Date.UTC(year,month-1,day)-Date.UTC(year,0,1))/86400000;
        if (id === 'year-dots') {
            text(String(year), 24, 20, 29, s.ink, 160, 'left', 800).font = 'digits';
            text(Math.floor(yearP * 100) + '%', 213, 28, 13);
            for (let i = 0; i < total; i++) {
                const m = add('circle', 24 + i % 25 * 10, 72 + Math.floor(i / 25) * 10, 7, 7, i === passed ? '#CF6340' : s.accent);
                m.opacity = i <= passed ? 1 : .15;
            }
            text('已过 ' + passed + ' 天', 24, 270, 12);
            text('剩余 ' + (total - passed) + ' 天', 174, 270, 12);
        }
        else if (id === 'year-arc') {
            ring(yearP, Math.floor(yearP * 100) + '%', String(year));
            text(passed + ' 天已过', 24, 270, 12);
            text((total - passed) + ' 天剩余', 180, 270, 12);
        }
        else {
            text(String(year), 24, 20, 18);
            text(Math.floor(yearP * 100) + '%', 220, 20, 13);
            for (let i = 0; i < 12; i++) {
                const x = 24 + i % 4 * 66, y = 72 + Math.floor(i / 4) * 67;
                text(String(i + 1), x, y, 12);
                rect(x, y + 20, 50, 35, s.accent, 4).opacity = .13;
                const p = i < month - 1 ? 1 : i === month - 1 ? day / new Date(year, month, 0).getDate() : 0;
                if (p > 0)
                    rect(x, y + 20, 50 * p, 35, s.accent, 4);
            }
        }
    }
    else if (id.startsWith('battery-')) {
        const value = Number.isFinite(cap.percent) && cap.percent! >= 0 ? Math.max(0, Math.min(100, cap.percent!)) : null, n = value === null ? '—' : String(value);
        if (id === 'battery-ring')
            ring((value ?? 0) / 100, n, '本机电量');
        else if (id === 'battery-cell') {
            text('本机电量', 24, 22, 18);
            const shell = rect(83, 78, 134, 194, s.ink, 15);
            shell.stroke = 5;
            shell.opacity = 1;
            rect(132, 66, 36, 8, s.ink, 2);
            if (value !== null)
                rect(88, 267 - 184 * value / 100, 124, 184 * value / 100, s.accent, 10);
            rect(91,133,118,101,s.background,5).opacity=.94;
            text(n, 88, 137, 87, s.ink, 124, 'center', 800).font = 'digits';
        }
        else {
            text('本机电量', 34, 34, 14);
            text(n, 45, 88, 102, s.ink, 210, 'center', 400).font = 'monospace';
            for (let i = 0; i < 10; i++) {
                rect(34 + i * 24, 238, 18, 29, s.ink).opacity = .1;
                if (value !== null && value > i * 10)
                    rect(34 + i * 24, 238, 18 * Math.min(1, (value - i * 10) / 10), 29, s.ink);
            }
        }
    }
    else if (id.startsWith('agenda-')) {
        text(id === 'agenda-paper' ? '日程小记' : '接下来', 24, 24, 19);
        const events = agendaItems(cap, tick).slice(0, 3);
        if (!events.length)
            text('暂无日程', 24, 123, 24);
        events.forEach((e, i) => { const y = 83 + i * 65; text(e.allDay?'全天':timeText(e.start), 24, y, 13, s.accent, 50);if(new Date(e.start).toDateString()!==now.toDateString())text((new Date(e.start).getMonth()+1)+'/'+new Date(e.start).getDate(),24,y+24,10,s.accent,50); text(e.title, 90, y, i === 0 && id === 'agenda-editorial' ? 22 : 17, s.ink, 185, 'left', 500); if (e.location)
            text(e.location, 90, y + 27, 11, s.ink, 185).opacity = .55; if (id === 'agenda-paper' || id === 'agenda-editorial' && i === 0)
            line(24, y + 48, 276, y + 48, s.ink, .3); if (id === 'agenda-timeline'&&i<events.length-1)
            line(77, y + 4, 77, y + 65, s.accent, .5); });
    }
    else if (id.startsWith('course-')) {
        if (id === 'course-week') {
            text('周课表', 24, 20, 17);
            const wk = semesterWeek(cap.semester ?? '', tick);
            text(!cap.semester?'导入课表':wk<1?'未开学':(cap.courses??[]).length&&wk>Math.max(...(cap.courses??[]).map(c=>c.lastWeek))?'学期已结束':'第 '+Math.max(1,wk)+' 周',204,20,12,s.ink,72,'right');
            const items = weekLessons(cap, Math.max(1, wk)), days = items.some(e => e.day > 5) ? 7 : 5, col = 234 / days, start = Math.min(480, ...items.map(e => new Date(e.event.start).getHours() * 60)), end = Math.max(1080, ...items.map(e => new Date(e.event.end).getHours() * 60 + new Date(e.event.end).getMinutes())), span = Math.max(60, end - start);
            ['一', '二', '三', '四', '五', '六', '日'].slice(0, days).forEach((v, i) => { text(v, 48 + i * col, 60, 12, s.ink, col, 'center'); });
            for (let i = 0; i < 5; i++) {
                const stamp=Math.round(start+span*i/4);text(('0'+Math.floor(stamp/60)).slice(-2)+':'+('0'+stamp%60).slice(-2),10,85+i*44,8.5,s.ink,32,'right');
                line(46, 92 + i * 44, 282, 92 + i * 44, s.ink, .2);
            }
            items.forEach(e => { const d = new Date(e.event.start), y = 89 + (d.getHours() * 60 + d.getMinutes() - start) / span * 177, h = Math.max(12, (e.event.end - e.event.start) / 60000 / span * 177), w = (col - 3) / Math.max(1, e.lanes), x = 48 + (e.day - 1) * col + e.lane * w; rect(x, y, w * .82, h, ['#CEDAD6', '#DDD5E5', '#E2D6BD'][e.day % 3], 3); if(w>=12&&h>=14){const label=text(e.event.title,x+2,y+2,Math.min(11,w*.45),'#303C37',Math.max(1,w-4));label.h=Math.max(1,h-4);} });
        }
        else {
            const events = courseInstances(cap, tick).filter(e => e.end > tick).slice(0, 3);
            text(events[0] && events[0].start <= tick ? '正在上课' : '接下来', 24, 22, 16);
            if (!events.length)
                text((cap.courses ?? []).length ? '暂无后续课程' : '导入你的课表', 24, 126, 25);
            else if (id === 'course-next') {
                const e = events[0];
                const title=text(e.title, 24, 83, 36, s.ink, 252, 'left', 600);title.lines=2;title.h=96;
                text((new Date(e.start).toDateString()===now.toDateString()?'':(new Date(e.start).getMonth()+1)+'月'+new Date(e.start).getDate()+'日 · ')+timeText(e.start)+'—'+timeText(e.end), 24, 234, 15);
                text(e.location, 24, 266, 12);
            }
            else
                events.forEach((e, i) => { const y = 77 + i * 66; rect(21, y, 258, 57, templateContrastInk(s.ink)==='#FFFFFF'?'#FFFFFF':'#000000', 5).opacity = templateContrastInk(s.ink)==='#FFFFFF'?.6:.18; text(timeText(e.start), 29, y + 12, 12, s.accent, 50); text(e.title, 91, y + 9, 17, s.ink, 172); text(e.location, 91, y + 34, 11, s.ink, 172).opacity = .6; });
        }
    }
    else if (id.startsWith('world-')) {
        const cityLabel = (cap.city ?? '').trim() || clockCity(zone);
        if (id === 'world-dial') {
            drawDial();
            text(cityLabel, 75, 207, 11, s.ink, 88); text(hh + ':' + mm, 167, 207, 11, s.ink, 58, 'right');
        }
        else if (id === 'world-duo') {
            text('本地', 25, 25, 17, s.ink, 110, 'center');
            text(cityLabel, 166, 25, 17, s.accent, 110, 'center');
            const local = new Date(tick);
            [('0' + local.getHours()).slice(-2), hh].forEach((v, i) => { text(v, 25 + i * 141, 74, 78, i ? s.accent : s.ink, 110, 'center', 800).font = 'digits'; text(i ? mm : ('0' + local.getMinutes()).slice(-2), 25 + i * 141, 177, 78, i ? s.accent : s.ink, 110, 'center', 800).font = 'digits'; });
        }
        else {
            text(cityLabel, 24, 24, 18);
            text(hh + ':' + mm, 21, 103, 83, s.ink, 258, 'center', 800).font = 'digits';
            text((zoned.getUTCMonth() + 1) + '月' + zoned.getUTCDate() + '日', 24, 270, 13);
        }
    }
    else if (id.startsWith('lunar-')) {
        const l = lunarReading(tick), parts = l.date.split(' ');
        if (id === 'lunar-phase') {
            const lunarNames: string[] = ['', '初一', '初二', '初三', '初四', '初五', '初六', '初七', '初八', '初九', '初十', '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十', '廿一', '廿二', '廿三', '廿四', '廿五', '廿六', '廿七', '廿八', '廿九', '三十'];
            const found = lunarNames.indexOf(parts[1] ?? '十五'), lDay = found > 0 ? found : 15;
            const phaseName = lDay === 1 || lDay === 30 ? '朔月' : lDay <= 6 ? '蛾眉月' : lDay <= 9 ? '上弦月' : lDay <= 14 ? '盈凸月' : lDay <= 16 ? '望月' : lDay <= 21 ? '亏凸月' : lDay <= 24 ? '下弦月' : '残月';
            text(l.year, 24, 20, 12.5, s.ink, 130, 'left', 500).opacity = .68;
            text(phaseName, 176, 20, 12.5, s.accent, 100, 'right', 600);
            const lightDial = personal.palette === 'cream', earthshine = '#131B2A';
            if (lightDial) {
                const well = add('circle', 60, 34, 180, 180, '#161E2E');
                well.shadowBlur = 10; well.shadowY = 4; well.shadowColor = '#00000028';
            }
            const corona = rect(44, 18, 212, 212, '#EAD8B828', 106);
            corona.end = (lightDial ? '#161E2E' : s.background) + '00'; corona.radial = true;
            for (let i = 0; i < 60; i++) {
                const a = i * Math.PI / 30, major = i % 5 === 0, inner = 84 - (major ? 5.5 : 2.2);
                const tk = line(150 + Math.sin(a) * inner, 124 - Math.cos(a) * inner, 150 + Math.sin(a) * 84, 124 - Math.cos(a) * 84, major ? s.accent : (lightDial ? '#F4EFE4' : s.ink), major ? 1.1 : .45);
                tk.opacity = major ? .65 : .22;
            }
            arc(150, 124, 68, 0, 360, lightDial ? '#F4EFE4' : s.ink, .5).opacity = .16;
            add('circle', 98, 72, 104, 104, earthshine);
            const moon = rect(98, 72, 104, 104, '#FFFDF7', 52);
            moon.end = '#C2B192'; moon.radial = true; moon.fx = 0.36; moon.fy = 0.34;
            add('circle', 118, 92, 26, 20, '#6E6352').opacity = .12;
            add('circle', 152, 122, 30, 24, '#6E6352').opacity = .1;
            add('circle', 124, 134, 18, 15, '#6E6352').opacity = .09;
            add('circle', 162, 94, 14, 12, '#6E6352').opacity = .08;
            if (lDay === 1 || lDay === 30) {
                add('circle', 97.5, 71.5, 105, 105, earthshine).opacity = .92;
            }
            else if (lDay !== 15 && lDay !== 16) {
                const waxing: boolean = lDay < 15, side: number = waxing ? -1 : 1;
                const k = waxing ? Math.cos((lDay / 15) * Math.PI) : Math.cos(((30 - lDay) / 14) * Math.PI);
                const R = 52.6, kr = R * .5523, ox = 150 + side * R, tx = 150 - side * k * R, kt = -side * k * R * .5523;
                const f = (n: number): string => String(Math.round(n * 100) / 100);
                const sh = add('path', 0, 0, 300, 300, earthshine);
                sh.path = 'M 150 ' + f(124 - R)
                    + ' C ' + f(150 + side * kr) + ' ' + f(124 - R) + ' ' + f(ox) + ' ' + f(124 - kr) + ' ' + f(ox) + ' 124'
                    + ' C ' + f(ox) + ' ' + f(124 + kr) + ' ' + f(150 + side * kr) + ' ' + f(124 + R) + ' 150 ' + f(124 + R)
                    + ' C ' + f(150 + kt) + ' ' + f(124 + R) + ' ' + f(tx) + ' ' + f(124 + kr) + ' ' + f(tx) + ' 124'
                    + ' C ' + f(tx) + ' ' + f(124 - kr) + ' ' + f(150 + kt) + ' ' + f(124 - R) + ' 150 ' + f(124 - R) + ' Z';
                sh.opacity = .92;
            }
            arc(150, 124, 52, 0, 360, '#FFF8E8', .7).opacity = .22;
            const lDate = text(l.date, 24, 222, 28, s.ink, 252, 'center', 600); lDate.font = 'serif';
            text(month + '月' + day + '日 · ' + week, 40, 265, 11.5, s.ink, 220, 'center', 500).opacity = .58;
        }
        else {
            text(l.year, 24, 22, 16);
            if (id === 'lunar-seal') {
                (parts[0] ?? '').split('').forEach((letter, index) => { text(letter, 27, 85 + index * 29, 24, s.ink, 60, 'center'); });
                text(parts[1] ?? '', 114, 57, 65, s.ink, 150).font = 'serif';
            }
            else {
                text(parts[0] ?? '', 24, 80, 52, s.ink, 252).font = 'serif';
                text(parts[1] ?? '', 24, 160, 52, s.ink, 252).font = 'serif';
            }
            date();
        }
    }
    else if (id === 'pet-battery') {
        s.height = wide ? 150 : 300;
        const level = batteryLevel(cap), dial = petBatteryDial(wide, level);
        const stroke = dial.stroke;
        // The depth stays inside the same open groove; there is no detached halo or second rim.
        arc(dial.cx, dial.cy + stroke * .13, dial.radius, BATTERY_RING_START, BATTERY_RING_SWEEP, s.ink, stroke * 1.03).opacity = .19;
        arc(dial.cx, dial.cy, dial.radius, BATTERY_RING_START, BATTERY_RING_SWEEP, s.ink, stroke * .88).opacity = .09;
        if (level > 0) {
            const sweep = BATTERY_RING_SWEEP * level / 100;
            const statusTint = batteryTint(cap, s.ink), portraitTint = petPortraitTint(photo?.src ?? '', photo?.color);
            const pigment = portraitTint ? (statusTint === s.ink
                ? blendBatteryPigment(portraitTint, s.ink, .42)
                : blendBatteryPigment(statusTint, portraitTint, .30)) : statusTint;
            const fresh = cap.refreshState === 'failed' ? .45 : 1;
            const band = (cy: number, radius: number, length: number, width: number, flare: number,
                color: string, opacity: number): void => {
                const m = add('path', dial.cx, cy, width, flare, color);
                m.path = batteryRibbonPath(dial.cx, cy, radius, length, width, flare);
                m.r = radius; m.start = BATTERY_RING_START; m.sweep = length; m.opacity = opacity;
            };
            band(dial.cy + stroke * .11, dial.radius, sweep, stroke, stroke * .64,
                blendBatteryPigment(pigment, '#16100E', .34), fresh);
            band(dial.cy - stroke * .13, dial.radius, sweep, stroke * .80, stroke * .59,
                blendBatteryPigment(pigment, '#FFF2DC', .17), fresh);
            if (sweep > 7) {
                band(dial.cy - stroke * .25, dial.radius + stroke * .13, sweep - 2, stroke * .14, stroke * .14,
                    blendBatteryPigment(pigment, '#FFF6E8', .63), fresh * .67);
            }
        }
        const value = text(level < 0 ? '—' : String(level) + '%', dial.cx - dial.valueWidth / 2,
            dial.valueY, dial.valueSize, s.ink, dial.valueWidth, 'center', 800);
        value.font = 'digits';
        const status = batteryStatus(cap);
        if (wide) {
            text('本机电量', 22, status === '本机电量' ? 57 : 45, 24, s.ink, 113, 'left', 730);
            if (status !== '本机电量') text(status, 23, 79, 14, s.ink, 109, 'left', 590).opacity = .73;
        } else {
            text(status, dial.cx - 82, dial.cy - 12, 21, s.ink, 164, 'center', 650).opacity = .83;
        }
        const pointer = dial.pointer;
        if (pointer.size > 0) {
            const face = petBatteryFace(level, cap.charging === true, cap.chargeState === 'full', cap.refreshState === 'failed');
            const portrait = image(petPoseSource(card.elements, face) || (photo?.src ?? ''), pointer.x, pointer.y, pointer.size, pointer.size);
            if (portrait) {
                portrait.fit = 'contain';
            } else {
                const x = pointer.x, y = pointer.y, size = pointer.size;
                rect(x + size * .28, y + size * .08, size * .15, size * .39, s.accent, size * .075).angle = -14;
                rect(x + size * .55, y + size * .08, size * .15, size * .39, s.accent, size * .075).angle = 14;
                rect(x + size * .15, y + size * .34, size * .70, size * .53, s.accent, size * .24);
                const eyes = templateContrastInk(s.accent);
                rect(x + size * .35, y + size * .53, size * .07, size * .11, eyes, size * .035);
                rect(x + size * .58, y + size * .53, size * .07, size * .11, eyes, size * .035);
            }
        }
    }
    else if (id === 'pet-weather') {
        s.height = wide ? 150 : 300;
        const snapshot = cap.weatherSnapshot;
        const point = snapshot ? weatherPointAt(snapshot, tick) : null;
        const artwork = weatherArtwork(point?.condition ?? '');
        const hasPaper = /^#[0-9A-Fa-f]{6}$/.test(card.paper);
        if (personal.background !== 'smart') {
            const wash = rect(0, 0, 300, s.height, s.background);
            if (!hasPaper) wash.end = s.accent;
            if (!hasPaper) {
                const light = rect(0, 0, 300, s.height, '#FFFFFF54');
                light.end = '#FFFFFF00'; light.radial = true; light.fx = .62; light.fy = .03;
            }
        }
        const box = petTemplatePortraitBox(id, wide);
        if (photo) {
            const pet = image((wide ? petPoseSource(card.elements, 'cheer') : '') || photo.src,
                box.x, box.y, box.size, box.size, 1);
            if (pet) { pet.fit = 'contain'; pet.angle = wide ? 10 : -8; }
        }
        if (point) {
            const icon = image('fridge-weather:' + artwork, wide ? 15 : 24, wide ? 55 : 17,
                wide ? 36 : 44, wide ? 36 : 44, 2);
            if (icon) icon.fit = 'contain';
        }
        const temp = point ? String(Math.round(point.celsius)).replace('-', '−') + '°' : '—';
        const digit = text(temp, wide ? 57 : 24, wide ? 39 : 56, wide ? 68 : 92, s.ink,
            wide ? 154 : 190, 'left', 650);
        // Only the temperature changes depth. The weather icon stays above
        // the portrait in both modes and outside the silhouette's read area.
        digit.layer = personal.petForeground !== false ? 0 : 2;
        if (wide || !point) {
            const city = text(snapshot?.city || '设置城市', wide ? 18 : 23, wide ? 21 : 82,
                wide ? 13 : 15, s.ink, wide ? 137 : 158, 'left', 650);
            city.layer = 2;
        }
        if (wide && point?.condition) text(point.condition, 18, 116, 11, s.ink, 127, 'left', 550).layer = 2;
        return s;
    }
    else if (isPetTemplate(id)) {
        s.height = wide ? 150 : 300;
        const clock = id === 'pet-depth-clock';
        const front = clock && personal.petForeground !== false;
        const performance = clock ? undefined : petCountdownPerformance(left);
        const offset = performance ? petDuetOffset(id, wide, performance.readout) : 0;
        const box = petTemplatePortraitBox(id, wide, offset), px = box.x, py = box.y, size = box.size;
        let hasMatchedSpace = false;
        if (clock) {
            const roomBg = personal.petBackdrop === 'space'
                ? card.elements.find(e => e.kind === 'image' && e.text === 'pet-room-backdrop' && e.src.length > 0)
                : undefined;
            const roomFg = personal.petBackdrop === 'space'
                ? card.elements.find(e => e.kind === 'image' && e.text === 'pet-room-foreground' && e.src.length > 0)
                : undefined;
            const hasRoom = !!roomBg;
            hasMatchedSpace = !!roomBg && !!roomFg;
            if (roomBg) {
                const bgImg = image(roomBg.src, 0, 0, 300, s.height, 0);
                if (bgImg) bgImg.fit = 'cover-host';
            }
            const customInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink) ? card.ink : '';
            const clockColor = hasRoom ? (customInk || '#FFFFFF') : s.ink;
            const dateLabel = text(month + '月' + day + '日 · ' + shortWeek,
                hasRoom ? (wide ? 22 : 22) : 22, hasRoom ? 20 : (wide ? 117 : 20),
                wide ? 13 : 15, clockColor, hasRoom ? (wide ? 136 : 256) : (wide ? 123 : 222),
                hasRoom && !wide ? 'center' : 'left', 600);
            const clockDigits = text(hh + ':' + mm, hasRoom ? (wide ? 18 : 18) : (wide ? 20 : 14),
                hasRoom ? (wide ? 44 : 42) : (wide ? 13 : 43),
                hasRoom ? (wide ? 60 : 84) : (wide ? 78 : 99), clockColor,
                hasRoom ? (wide ? 185 : 264) : (wide ? 255 : 272),
                hasRoom && !wide ? 'center' : 'left', hasRoom ? 700 : 800);
            if (!hasRoom) clockDigits.font = 'digits';
            if (hasRoom) {
                // Keep contrast on the glyphs with a soft ambient shadow; never mask the environment.
                const shadow = templateContrastInk(clockColor) === '#FFFFFF' ? '#FFFFFF88' : '#00000066';
                clockDigits.shadowBlur = 10; clockDigits.shadowY = 2; clockDigits.shadowColor = shadow;
                dateLabel.shadowBlur = 5; dateLabel.shadowY = 1; dateLabel.shadowColor = shadow;
            }
            if (!front) {
                clockDigits.layer = 2;
                if (hasRoom) dateLabel.layer = 2;
            }
            if (roomFg) {
                // Draw XiaoTie cleanly in front of the lower clock strokes (layer 1 > layer 0)
                // without any hard rectangular clip line across the digits.
                const fgImg = image(roomFg.src, 0, 0, 300, s.height, 1);
                if (fgImg) fgImg.fit = 'cover-host';
            }
        }
        if (hasMatchedSpace) {
            // Matched 3D space foreground already renders XiaoTie in exact perspective.
        } else if (photo) {
            const face = performance?.pose ?? (!photo.depthEnabled && (hour < 6 || hour >= 22) ? 'sleep' : 'rest');
            const posed = petPoseSource(card.elements, face);
            const src = posed || (clock && photo.depthEnabled && photo.depthForeground ? photo.depthForeground : photo.src);
            const portrait = image(src, px, py, size, size, front ? 3 : 1);
            if (portrait) {
                portrait.fit = 'contain';
            }
        } else {
            // The fallback is drawn after the clock/weather digits too, so depth preview works without a file.
            rect(px + size * .33, py + size * .16, size * .13, size * .37, s.accent, size * .065).angle = -16;
            rect(px + size * .54, py + size * .16, size * .13, size * .37, s.accent, size * .065).angle = 16;
            rect(px + size * .21, py + size * .38, size * .58, size * .44, s.accent, size * .21);
            const eyes = templateContrastInk(s.accent);
            rect(px + size * .38, py + size * .53, size * .055, size * .10, eyes, size * .025);
            rect(px + size * .565, py + size * .53, size * .055, size * .10, eyes, size * .025);
        }

        if (performance) {
            const x = Math.max(9, (wide ? 131 : 132) + offset);
            const width = Math.min(152, 289 - x);
            const align = 'left';
            text(cap.title?.trim() || '重要日子', x, wide ? 18 : 41, wide ? 14 : 16, s.ink, width, align, 650).opacity = .84;
            const number = text(performance.readout, x, wide ? 35 : 87, wide ? 89 : 105,
                s.ink, width, align, 800);
            number.font = 'digits';
            number.layer = 2;
            number.h = wide ? 82 : 125;
            text(performance.line, x, wide ? 120 : 225, wide ? 14 : 18,
                s.ink, width, align, 650).opacity = .82;
        }
    }
    else if (id.startsWith('album-')) {
        const album = activeAlbum(cap, tick), cover = album.cover;
        if (id === 'album-standby') {
            drawTactileTurntable(s, cover, album.title, album.artist, s.ink, s.accent, templateContrastInk(s.background) === '#FFFFFF');
        }
        else {
            if (id === 'album-record') {
                add('circle', 99, 30, 183, 183, '#252724');
                for (let i = 0; i < 12; i++)
                    arc(190, 121, 40 + i * 4, 0, 360, '#52584C', .4);
                if(!cover)rect(22,42,164,164,'#EFE7D8',3);image(cover, 22, 42, 164, 164);
            }
            else if (id === 'album-sleeve') {
                rect(42, 21, 216, 203, '#DCD3BE', 3);
                image(cover, 62, 39, 176, 150);
            }
            else
                image(cover, 18, 18, 264, 206);
            if (!cover)
                text('选择本地封面', id==='album-record'?28:45, 100, id==='album-record'?16:20, id==='album-record'||id==='album-sleeve'?'#40382C':s.ink, id==='album-record'?152:210, 'center');
            text(album.title || '专辑名称', 24, 243, 20, s.ink, 252, 'left', 600);
            text(album.artist || '', 24, 272, 12, s.ink, 252).opacity = .6;
        }
    }
    else
        drawDial();
    return s;
}
