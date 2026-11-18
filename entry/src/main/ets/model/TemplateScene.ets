import { portraitPhotoFrame, photoClockLayout, photoClockDepthAllowed } from './TemplatePhotoComposition';
import { compositionDefinition } from './CompositionCatalog';
import { templatePhotoBox, templateSubjectBox } from './TemplatePhotoGeometry';
import { compositionOwner, compositionColors } from './CompositionCatalog';
import { validDay } from './HolidayCalendar';
import { activeAlbum } from './AlbumRotation';
import { FridgeCard, CapBlock, CanvasElement } from './CardSchema';
import { calendarCells, progressOf, daysLeftOf } from './CapabilityCalendar';
import { clockOffset, lunarReading } from './TimeCapabilities';
import { agendaItems, timeText, semesterWeek, courseInstances } from './CapabilityData';
import { weekLessons } from './TimetableLayout';
import { depthPhotoBox } from './DepthComposition';
import { TemplateMark, TemplateScene } from './TemplateSceneTypes';
import { drawAppleWatchHands, drawNumeralsDuoPair, drawTactileTurntable } from './TemplateHorology';
import { compositionScene } from './CompositionScene';
export { TemplateMark, TemplateScene } from './TemplateSceneTypes';
export function templateColors(card: FridgeCard): string[] {
    const id = card.template?.id ?? '', p = card.template?.palette ?? '';
    const face=compositionDefinition(id)??compositionOwner(id);if(face)return compositionColors(face.id,p);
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
    if (id === 'album-record')
        return ['#D87C4E', '#38231B', '#273F85'];
    if (id === 'album-cover')
        return ['#1C2C63', '#E9EDFF', '#A4B7EA'];
    return ['#F1EDE3', '#403B30', '#9A6048'];
}
export function templateContrastInk(color:string):string {const light=parseInt(color.slice(1,3),16)*.2126+parseInt(color.slice(3,5),16)*.7152+parseInt(color.slice(5,7),16)*.0722;return light>155?'#26312A':'#FFFFFF';}
export function templatePhoto(card: FridgeCard): CanvasElement | undefined { return card.elements.find(e => e.kind === 'image' && e.src.length > 0); }
/** Logical 300-square scene. All hosts consume the same positions and reading data. */
export function cardTemplateScene(card: FridgeCard, tick: number): TemplateScene {
    tick = Number.isFinite(tick)&&tick>0?tick:Date.now();
    const composed=compositionScene(card,tick);if(composed)return composed;
    const s = new TemplateScene(), colors = templateColors(card);
    s.background = colors[0];
    s.ink = colors[1];
    s.accent = colors[2];
    const cap: CapBlock = card.capability ?? { k: 'clock' };
    const id = card.template?.id ?? '', now = new Date(tick || Date.now()), zone = cap.zone ?? 'Asia/Shanghai', zoned = cap.k==='worldclock'?new Date(tick-clockOffset(zone,tick)*3600000):now;
    const hour = cap.k === 'worldclock' ? zoned.getUTCHours() : now.getHours(), minute = cap.k === 'worldclock' ? zoned.getUTCMinutes() : now.getMinutes(), hh = ('0' + hour).slice(-2), mm = ('0' + minute).slice(-2), day = now.getDate(), month = now.getMonth() + 1, year = now.getFullYear(), week = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'][now.getDay()];
    const add = (kind: string, x: number, y: number, w: number, h: number, color: string = s.ink): TemplateMark => { const m = new TemplateMark(); m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color; s.marks.push(m); return m; };
    const text = (value: string, x: number, y: number, size: number = 16, color: string = s.ink, width: number = 250, align: string = 'left', weight: number = 400): TemplateMark => { const m = add('text', x, y, Math.max(1,Math.min(width,300-x)), Math.max(1,Math.min(size*1.2,s.height-y)), color); m.text = value.trim().replace(/\s+/g,' '); m.size = size; m.align = align; m.weight = weight; return m; };
    const rect = (x: number, y: number, w: number, h: number, color: string, r: number = 0): TemplateMark => { const m = add('rect', x, y, w, h, color); m.r = r; return m; };
    const arc = (x: number, y: number, r: number, start: number, sweep: number, color: string, width: number): TemplateMark => { const m = add('arc', x, y, r * 2, r * 2, color); m.r = r; m.start = start; m.sweep = sweep; m.stroke = width; return m; };
    const line = (x: number, y: number, a: number, b: number, color: string = s.ink, width: number = 1): TemplateMark => { const m = add('line', x, y, a, b, color); m.stroke = width; return m; };
    const image = (src: string, x: number, y: number, w: number, h: number, layer: number = 1): void => { if (src) {
        const m = add('image', x, y, w, h);
        m.src = src;
        m.layer = layer;
    } };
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
        const hand = (deg: number, len: number, width: number): void => { const rad = deg * Math.PI / 180; line(150 - Math.sin(rad) * 7, 150 + Math.cos(rad) * 7, 150 + Math.sin(rad) * len, 150 - Math.cos(rad) * len, '#FFFAF0', width); };
        hand((hour % 12) * 30 + minute / 2, 65, 7);
        hand(minute * 6, 99, 3.6);
        add('circle', 146, 146, 8, 8, '#FFFAF0');
    }
    else if (id === 'standby') {
        text(hh + ':' + mm, 16, 104, 82, s.ink, 268, 'center', 200);
        date();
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
        text(['周日', '周一', '周二', '周三', '周四', '周五', '周六'][now.getDay()], 115, 86, 11.5, s.ink, 70, 'center', 500).opacity = .62;
        rect(135, 188, 30, 22, lightDial ? '#DDD4C3' : '#0B1019', 4.5);
        const winRim = rect(135.5, 188.5, 29, 21, s.ink, 4.5); winRim.stroke = .8; winRim.opacity = .28;
        text(String(day), 135, 192, 13, s.accent, 30, 'center', 700);
        drawAppleWatchHands(s, 150, 150, hour, minute, lightDial ? '#2F2A24' : '#DDD6C7', lightDial ? '#FAF5E8' : '#FAF3E3', s.accent, .95);
    }
    else if (id === 'flip') {
        [hh, mm].forEach((v, i) => { const x = 15 + i * 141; rect(x, 54, 128, 190, '#30322F', 12).end = '#212320'; text(v, x, 80, 100, '#F0EEE5', 128, 'center', 800).font = 'digits'; line(x, 149, x + 128, 149, '#121412', 2); });
        date();
    }
    else if (id === 'portrait' || id === 'portrait-magazine') {
        s.height=300*card.h/card.w;
        const subject=photo?.depthEnabled&&!!photo.depthForeground,subjectMode=subject&&personal.photoMode!=='photo',safeDepth=photoClockDepthAllowed(card);
        const pos=personal.clockPosition??'top',clock=photoClockLayout(300,s.height,pos,id),ink=personal.clockInk||(id==='portrait-magazine'&&photo?'#FFFFFF':s.ink);
        if(photo){
          const frame=portraitPhotoFrame(card,photo);
          if(subjectMode){image(photo.depthForeground,frame.x,frame.y,frame.w,frame.h,safeDepth?3:1);}
          else{
            image(photo.src,frame.x,frame.y,frame.w,frame.h);
            if(id==='portrait-magazine'&&ink==='#FFFFFF'){
              const scrimH=Math.min(108,s.height*.38);
              if(pos.startsWith('bottom')){const sc=rect(0,Math.max(0,s.height-scrimH),300,scrimH,'#06090F00');sc.end='#06090F58';sc.layer=1;}
              else{const sc=rect(0,0,300,scrimH,'#06090F4E');sc.end='#06090F00';sc.layer=1;}
            }
            if(subject&&personal.depth){const box=templateSubjectBox(photo,frame);image(photo.depthForeground,box.x,box.y,box.w,box.h,safeDepth?3:1);}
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
        if(photo)image(photo.src,0,0,300,212);else text('选择你的照片',24,174,22,s.ink,252,'center');
        rect(0,211,300,89,s.background);text(cap.title||'纪念日',20,236,17,s.ink,126);
        text(left===null?'—':String(Math.abs(left)),156,223,48,s.ink,104,'right',700).font='digits';text(left!==null&&left>0?'天后':'天',268,260,12);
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
            text(['周日', '周一', '周二', '周三', '周四', '周五', '周六'][now.getDay()], 192, 34, 12.5, c1, 86, 'right', 600);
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
            const week = semesterWeek(cap.semester ?? '', tick);
            text(!cap.semester?'导入课表':week<1?'未开学':(cap.courses??[]).length&&week>Math.max(...(cap.courses??[]).map(c=>c.lastWeek))?'学期已结束':'第 '+Math.max(1,week)+' 周',204,20,12,s.ink,72,'right');
            const items = weekLessons(cap, Math.max(1, week)), days = items.some(e => e.day > 5) ? 7 : 5, col = 234 / days, start = Math.min(480, ...items.map(e => new Date(e.event.start).getHours() * 60)), end = Math.max(1080, ...items.map(e => new Date(e.event.end).getHours() * 60 + new Date(e.event.end).getMinutes())), span = Math.max(60, end - start);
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
        if (id === 'world-dial') {
            drawDial();
            text(cap.city||'目的地',75,207,11,s.ink,88);text(hh+':'+mm,167,207,11,s.ink,58,'right');
        }
        else if (id === 'world-duo') {
            text('本地', 25, 25, 17, s.ink, 110, 'center');
            text(cap.city || '目的地', 166, 25, 17, s.accent, 110, 'center');
            const local = new Date(tick);
            [('0' + local.getHours()).slice(-2), hh].forEach((v, i) => { text(v, 25 + i * 141, 74, 78, i ? s.accent : s.ink, 110, 'center', 800).font = 'digits'; text(i ? mm : ('0' + local.getMinutes()).slice(-2), 25 + i * 141, 177, 78, i ? s.accent : s.ink, 110, 'center', 800).font = 'digits'; });
        }
        else {
            text(cap.city || '目的地', 24, 24, 18);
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
    else if (id.startsWith('album-')) {
        const album = activeAlbum(cap, tick), cover = album.cover;
        if (id === 'album-standby') {
            drawTactileTurntable(s, cover, album.title, album.artist, s.ink, s.accent, personal.palette === 'ink' || personal.palette === 'cobalt');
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
