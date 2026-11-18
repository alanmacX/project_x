import { TemplateScene, TemplateMark, copyTemplateMark } from './TemplateSceneTypes';
import { compositionSlot, compositionOwner, compositionColors } from './CompositionCatalog';
import { compositionDefinition, compositionLayout } from './CompositionCatalog';
import { copyCardTemplate } from './CardTemplate';
import { cardCapabilities } from './TemplateSources';
import { templatePhotoBox, templateSubjectBox } from './TemplatePhotoGeometry';
import { portraitPhotoFrame, photoClockDepthAllowed } from './TemplatePhotoComposition';
import { FridgeCard } from './CardSchema';
import { agendaItems, timeText, eventWhen, courseInstances } from './CapabilityData';
import { progressOf, daysLeftOf, calendarCells } from './CapabilityCalendar';
import { validDay } from './HolidayCalendar';
import { clockOffset, lunarReading } from './TimeCapabilities';
/** A face's data slots use its typography and color roles, not miniature standalone widgets. */
export function compositionScene(card: FridgeCard, tick: number): TemplateScene | undefined {
    const composition=compositionDefinition(card.template?.id??'');
    if(composition){
      const layout=compositionLayout(composition,card.w/card.h),out=new TemplateScene(),caps=cardCapabilities(card),colors=compositionColors(composition.id,card.template?.palette??'');
      out.width=layout.width;out.height=layout.height;out.background=colors[0];out.ink=colors[1];out.accent=colors[2];
      layout.slots.forEach((slot,index)=>{
        const item=new FridgeCard();item.template=copyCardTemplate(card.template,false);item.template!.id=slot.id;item.template!.sources=undefined;item.capability=caps[index]??{k:slot.kind};item.elements=card.elements;item.w=slot.w;item.h=slot.h;
        const scene=compositionScene(item,tick);if(!scene)return;const scale=slot.w/scene.width;
        for(const mark of scene.marks){const m=copyTemplateMark(mark);m.x=slot.x+m.x*scale;m.y=slot.y+m.y*scale;
          if(m.kind==='line'){m.w=slot.x+m.w*scale;m.h=slot.y+m.h*scale;}else{m.w*=scale;m.h*=scale;}
          m.r*=scale;m.size*=scale;m.stroke*=scale;out.marks.push(m);
        }
      });return out;
    }
    const id = card.template?.id ?? '', slot = compositionSlot(id), face = compositionOwner(id);
    if (!slot || !face)
        return undefined;
    const s = new TemplateScene(), colors = compositionColors(face.id, card.template?.palette ?? '');
    s.background = colors[0];
    s.ink = colors[1];
    s.accent = colors[2];
    s.width = 300;
    s.height = 300 * card.h / card.w;
    s.surface = slot.primary;
    const H = s.height, wide = H < 220, cap = card.capability ?? { k: slot.kind }, now = new Date(tick), hour = now.getHours(), min = now.getMinutes(), hh = ('0' + hour).slice(-2), mm = ('0' + min).slice(-2), date = (now.getMonth() + 1) + '月' + now.getDate() + '日', week = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][now.getDay()];
    const mark = (kind: string, x: number, y: number, w: number, h: number, color: string = s.ink): TemplateMark => { const m = new TemplateMark(); m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color; s.marks.push(m); return m; };
    const text = (value: string, x: number, y: number, size: number, w: number = 300 - x, align: string = 'left', font: string = 'sans-serif', lines: number = 1, height: number = size * 1.2 * lines): TemplateMark => { const m = mark('text', x, y, Math.max(1, Math.min(w, 300 - x)), Math.max(1, Math.min(height, H - y))); m.text = value.trim().replace(/\s+/g, ' '); m.size = size; m.align = align; m.font = font; m.lines = lines; return m; };
    const rect = (x: number, y: number, w: number, h: number, color: string, r: number = 0): TemplateMark => { const m = mark('rect', x, y, w, h, color); m.r = r; return m; };
    const line = (x: number, y: number, x2: number, y2: number, color: string = s.ink, width: number = .6): void => { const m = mark('line', x, y, x2, y2, color); m.stroke = width; };
    const arc = (x: number, y: number, r: number, start: number, sweep: number, color: string, width: number): TemplateMark => { const m = mark('arc', x, y, r * 2, r * 2, color); m.r = r; m.start = start; m.sweep = sweep; m.stroke = width; return m; };
    const image = (src: string, x: number, y: number, w: number, h: number, r: number = 0): TemplateMark => { const m = mark('image', x, y, w, h); m.src = src; m.layer = 1; m.r = r; return m; };
    const dateHead = (): void => { text(date, 22, 19, 13, 170); text(week, 215, 19, 13, 63, 'right'); };
    if (id === 'face-desk-clock') {
        text(week, 22, 22, 14, 110);
        text(hh + ':' + mm, 18, wide ? 43 : 56, wide ? 66 : 81, wide ? 152 : 264, 'left', 'digits');
    }
    else if (id === 'face-desk-calendar') {
        text(now.getFullYear() + ' / ' + ('0' + (now.getMonth() + 1)).slice(-2), 0, 0, H > 200 ? 30 : 17, 300);
        if (H > 200) {
            ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => { text(v, i * 43, 57, 20, 40, 'center'); });
            calendarCells(now).forEach((day, i) => { if (!day)
                return; const x = i % 7 * 43, y = 101 + Math.floor(i / 7) * 41; if (day === now.getDate())
                rect(x + 2, y - 2, 36, 36, s.accent, 18); const m = text(String(day), x, y, 24, 40, 'center'); if (day === now.getDate())
                m.color = accentInk(s.accent); });
        }
        else {
            ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => { const x = i * 43, d = new Date(now); d.setDate(now.getDate() - now.getDay() + i); if (i === now.getDay())
                rect(x + 1, 35, 37, H - 36, s.accent, 18); const a = text(v, x, 44, 14, 39, 'center'), b = text(String(d.getDate()), x, 77, 25, 39, 'center', 'digits'); if (i === now.getDay()) {
                a.color = accentInk(s.accent);
                b.color = accentInk(s.accent);
            } });
        }
    }
    else if (id === 'face-day-clock') {
        if (wide)
            text(date + ' · ' + week, 22, 19, 12, 133);
        else
            dateHead();
        text(hh + ':' + mm, wide ? 16 : 22, wide ? 47 : 40, wide ? 66 : 78, wide ? 150 : 256, 'left', 'digits');
    }
    else if (id === 'face-day-agenda') {
        const event = agendaItems(cap, tick)[0];
        text(event ? eventWhen(event, tick) : '接下来的日程', 0, 0, H > 120 ? 24 : 14, 300).color = s.accent;
        text(event?.title || '暂无日程', 0, H > 120 ? 44 : 26, H > 120 ? 33 : 25, 300, 'left', 'sans-serif', H > 120 ? 2 : 1, H > 120 ? 83 : 31);
        if (event?.location && H > 65)
            text(event.location, 0, H - 18, 14, 300).opacity = .6;
    }
    else if (id === 'face-day-battery') {
        const value = Number.isFinite(cap.percent) && (cap.percent ?? -1) >= 0 ? Math.min(100, cap.percent!) : null, label = value === null ? '—' : String(value);
        if (H > 65) {
            text(label + (value === null ? '' : '%'), 0, 0, 48, 300, 'center', 'digits');
            rect(0, H - 7, 300, 5, s.ink, 2).opacity = .2;
            if (value !== null)
                rect(0, H - 7, value * 3, 5, s.accent, 2);
        }
        else {
            arc(24, H / 2, 19, 0, 360, s.ink, 3).opacity = .18;
            arc(24, H / 2, 19, -90, (value ?? 0) * 3.6, s.accent, 3);
            text(label, 5, H / 2 - 9, 16, 38, 'center', 'digits');
            text('本机电量', 62, 1, 15, 238);
            text(cap.charging ? '充电中' : value === null ? '等待数据' : value + '%', 62, 25, 13, 238).opacity = .65;
        }
    }
    else if (id === 'face-study-clock') {
        text(hh + ':' + mm, 22, wide ? 26 : 25, wide ? 43 : 49, wide ? 112 : 180, 'left', 'digits');
        text(date + ' · ' + week, 22, wide ? 86 : 82, 12, wide ? 114 : 256);
    }
    else if (id === 'face-study-course') {
        const e = courseInstances(cap, tick)[0];
        text(e ? e.start <= tick ? '正在上课' : '下节课' : '课程表', 0, 0, 15, 300).color = s.accent;
        text(e?.title || ((cap.courses ?? []).length ? '暂无后续课程' : '导入课表'), 0, 30, H > 180 ? 37 : 30, 300, 'left', 'sans-serif', 2, Math.min(H - 65, 88));
        if (e) {
            text(eventWhen(e, tick), 0, H - 39, 14, 300);
            text(e.location, 0, H - 17, 12, 300).opacity = .65;
        }
    }
    else if (id === 'face-study-progress') {
        const p = progressOf('dayprogress', now);
        text('今天', 0, 0, 12, 150);
        text(Math.floor(p * 100) + '%', 150, 0, 12, 150, 'right');
        rect(0, H - 4, 300, 4, s.ink, 2).opacity = .15;
        rect(0, H - 4, 300 * p, 4, s.accent, 2);
    }
    else if (id === 'face-travel-world') {
        const zoned = new Date(tick - clockOffset(cap.zone ?? 'Asia/Shanghai', tick) * 3600000), h = zoned.getUTCHours(), m = zoned.getUTCMinutes(), cx = wide ? 86 : 150, cy = wide ? 81 : 129, r = wide ? 55 : 90;
        text(cap.city || '目的地', 22, 17, 13, wide ? 125 : 155);
        if (!wide)
            text(('0' + h).slice(-2) + ':' + ('0' + m).slice(-2), 187, 17, 17, 91, 'right', 'digits');
        for (let i = 0; i < 60; i++) {
            const a = i * Math.PI / 30, inner = r - (i % 5 === 0 ? 8 : 3);
            line(cx + Math.sin(a) * inner, cy - Math.cos(a) * inner, cx + Math.sin(a) * r, cy - Math.cos(a) * r, i % 5 ? s.ink : s.accent, i % 5 ? .35 : 1.4);
        }
        const hand = (a: number, len: number, width: number, color: string): void => { const rad = a * Math.PI / 180; line(cx, cy, cx + Math.sin(rad) * len, cy - Math.cos(rad) * len, color, width); };
        hand(h % 12 * 30 + m / 2, r * .56, 4, s.ink);
        hand(m * 6, r * .82, 2, s.accent);
        mark('circle', cx - 3, cy - 3, 6, 6, s.ink);
        if (wide)
            text('本地 ' + hh + ':' + mm, 174, 17, 12, 104, 'right');
    }
    else if (id === 'face-travel-countdown') {
        const left = cap.date && validDay(cap.date) ? daysLeftOf(cap.date, tick) : null, value = left === null ? '—' : String(Math.abs(left)), phase = left === null ? '天' : left < 0 ? '天前' : left === 0 ? '今天' : '天后';
        text(cap.title || '出发', 0, 0, H > 100 ? 23 : 15, H > 100 ? 300 : 170);
        text(value, H > 100 ? 0 : 175, H > 100 ? 44 : 0, H > 100 ? 92 : 37, H > 100 ? 300 : 99, H > 100 ? 'left' : 'right', 'digits');
        text(phase, H > 100 ? 0 : 276, H > 100 ? 161 : 25, H > 100 ? 22 : 12, H > 100 ? 300 : 24);
    }
    else if (id === 'face-memory-photo') {
        const photo = card.elements.find(e => e.kind === 'image' && e.src.length > 0), t = card.template!, box = wide ? [148, 16, 134, 118] : [138, 58, 140, 169];
        if (photo) {
            const frame=templatePhotoBox(photo,t,box[2],box[3],false),subject=t.depth&&photo.depthEnabled&&photo.depthForeground.length>0;
            const placed=subject?templateSubjectBox(photo,frame):frame;
            image(subject?photo.depthForeground:photo.src,box[0]+placed.x,box[1]+placed.y,placed.w,placed.h,subject?0:10).fit='contain';
        }
        const left = cap.date && validDay(cap.date) ? daysLeftOf(cap.date, tick) : null;
        const number = text(left === null ? '—' : String(Math.abs(left)), 22, wide ? 43 : 106, wide ? 57 : 88, wide ? 92 : 114, 'left', 'digits');
        number.layer = 2;
        text(left !== null && left > 0 ? '天后' : '天', wide ? 120 : 24, wide ? 90 : 218, wide ? 11 : 14, wide ? 22 : 100).layer = 2;
        const title = text(cap.title || '纪念日', 22, wide ? 112 : 244, wide ? 11 : 15, wide ? 116 : 256);
        title.layer = 2;
    }
    else if (id === 'face-memory-date') {
        text(date + ' · ' + week, 0, 0, Math.min(28, H / 1.2), 300).layer=2;
    }
    else if (id === 'face-memory-lunar') {
        const lunar = lunarReading(tick);
        text(lunar.year + ' · ' + lunar.date, 0, 0, Math.min(16, H / 1.2), 300).layer=2;
    }
    else if (id === 'face-night-clock') {
        if (!wide) {
            for (let i = 0; i < 30; i++) {
                const active = i <= Math.floor(min / 2);
                const d = mark('circle', 24 + i * 8.6, 18, 3.2, 3.2, active ? s.accent : s.ink);
                d.opacity = active ? .92 : .18;
            }
        }
        const head = text(date + ' · ' + week, wide ? 18 : 24, wide ? 18 : 32, wide ? 12 : 13, wide ? 148 : 252);
        head.opacity = .78;
        text(hh + ':' + mm, wide ? 16 : 20, wide ? 44 : 56, wide ? 68 : 90, wide ? 152 : 260, 'left', 'digits');
    }
    else if (id === 'face-night-agenda') {
        const event = agendaItems(cap, tick)[0];
        text(event ? eventWhen(event, tick) : '夜间日程', 0, 0, H > 120 ? 28 : 15, 300).color = s.accent;
        text(event?.title || '今晚暂无安排', 0, H > 120 ? 48 : 26, H > 120 ? 38 : 26, 300, 'left', 'sans-serif', H > 120 ? 2 : 1, H > 120 ? 108 : 34);
    }
    else if (id === 'face-night-battery') {
        const value = Number.isFinite(cap.percent) && (cap.percent ?? -1) >= 0 ? Math.min(100, cap.percent!) : null, label = value === null ? '—' : value + '%';
        if (H > 65) {
            text(cap.charging ? '充电中' : '电量', 0, 0, 26, 155).opacity = .74;
            text(label, 160, 0, 34, 140, 'right', 'digits');
            for (let i = 0; i < 10; i++) {
                const on = value !== null && value > i * 10;
                rect(i * 30, H - 18, 24, 14, on ? s.accent : s.ink, 4).opacity = on ? .95 : .16;
            }
        }
        else {
            for (let i = 0; i < 12; i++) {
                const on = value !== null && value > i * (100 / 12);
                rect(i * 15.5, 10, 11.5, 22, on ? s.accent : s.ink, 3).opacity = on ? .95 : .16;
            }
            text(label, 196, 4, 26, 104, 'right', 'digits');
        }
    }
    else if (id === 'face-duo-clock') {
        text(date + ' · ' + week, wide ? 18 : 22, wide ? 18 : 20, wide ? 12 : 13, wide ? 136 : 256).opacity = .72;
        text(hh + ':' + mm, wide ? 16 : 20, wide ? 40 : 42, wide ? 56 : 74, wide ? 140 : 260, 'left', 'digits');
    }
    else if (id === 'face-duo-countdown') {
        const left = cap.date && validDay(cap.date) ? daysLeftOf(cap.date, tick) : null, value = left === null ? '—' : String(Math.abs(left)), phase = left === null ? '天' : left < 0 ? '天前' : left === 0 ? '今天' : '天后';
        if (H > 150) {
            rect(0, 0, 300, H, s.ink, 36).opacity = .06;
            text(cap.title || '倒数日', 24, 26, 34, 252, 'left', 'sans-serif', 2, 86);
            text(value, 24, 132, 128, 252, 'left', 'digits');
            text(phase, 24, 314, 32, 252).color = s.accent;
        }
        else {
            text(cap.title || '倒数日', 0, 12, 26, 148);
            text(value, 152, 8, 34, 88, 'right', 'digits').color = s.accent;
            text(phase, 244, 15, 22, 56).color = s.accent;
        }
    }
    else if (id === 'face-duo-calendar') {
        rect(0, 0, 300, H, s.ink, 32).opacity = .06;
        text((now.getMonth() + 1) + '月', 18, 16, 26, 160).color = s.accent;
        ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => { text(v, 13 + i * 39, 54, 18, 38, 'center').opacity = .52; });
        calendarCells(now).forEach((d, i) => {
            if (!d) return;
            const col = i % 7, row = Math.floor(i / 7), x = 13 + col * 39, y = 86 + row * 34;
            if (d === now.getDate()) rect(x + 2, y - 3, 34, 30, s.accent, 15);
            const cell = text(String(d), x, y, 20, 38, 'center', 'digits');
            if (d === now.getDate()) cell.color = accentInk(s.accent);
        });
    }
    else if (id === 'face-portrait-clock') {
        const photo = card.elements.find(e => e.kind === 'image' && e.src.length > 0), t = card.template!;
        const glow = rect(0, 0, 300, H, s.background); glow.end = s.accent; glow.opacity = .18;
        if (photo) {
            const tempCard = new FridgeCard(); tempCard.w = 300; tempCard.h = H; tempCard.elements = card.elements; tempCard.template = copyCardTemplate(t, false); tempCard.template!.id = 'mix-portrait';
            const frame = portraitPhotoFrame(tempCard, photo), subject = photo.depthEnabled && !!photo.depthForeground, subjectMode = subject && t.photoMode !== 'photo', safeDepth = photoClockDepthAllowed(tempCard);
            if (subjectMode) {
                const fg = image(photo.depthForeground, frame.x, frame.y, frame.w, frame.h); fg.fit = 'contain'; fg.layer = safeDepth ? 3 : 1;
            }
            else {
                const bg = image(photo.src, frame.x, frame.y, frame.w, frame.h); bg.fit = t.photoFraming === 'cover' ? 'cover' : 'contain'; bg.layer = 1;
                if (t.photoFraming === 'cover' && frame.y > .5) {
                    const sky = rect(0, 0, 300, Math.min(H, frame.y + 1), s.background); sky.layer = 2;
                    const mistY = Math.max(0, frame.y - 1), mistH = Math.min(48, Math.max(0, H - mistY));
                    if (mistH > 1) { const mist = rect(0, mistY, 300, mistH, s.background); mist.end = s.background + '00'; mist.layer = 2; }
                }
                if (subject && t.depth) {
                    const box = templateSubjectBox(photo, frame), fg = image(photo.depthForeground, box.x, box.y, box.w, box.h);
                    fg.fit = 'contain'; fg.layer = safeDepth ? 3 : 1;
                }
            }
            const scrim = rect(0, H - (wide ? 54 : 82), 300, wide ? 54 : 82, '#0E121400'); scrim.end = '#0E1214AD'; scrim.layer = 2;
        }
        else {
            rect(wide ? 178 : 78, wide ? 18 : 116, wide ? 104 : 144, wide ? 114 : 124, s.accent, 72).opacity = .22;
            const hint = text('选择照片开启景深画报', wide ? 172 : 30, wide ? 66 : 168, wide ? 11 : 14, wide ? 116 : 240, 'center');
            hint.opacity = .72;
        }
        const ink = t.clockInk || (photo ? '#FFFFFF' : s.ink);
        const clock = text(hh + ':' + mm, wide ? 18 : 20, wide ? 42 : 46, wide ? 58 : 78, wide ? 146 : 260, wide ? 'left' : 'center', 'digits');
        clock.layer = 2; clock.color = ink;
    }
    else if (id === 'face-portrait-date') {
        const hasPhoto = card.elements.some(e => e.kind === 'image' && e.src.length > 0), ink = card.template?.clockInk || (hasPhoto ? '#FFFFFF' : s.ink);
        const m = text(date + ' · ' + week, 0, 0, Math.min(20, H / 1.25), 300, H < 40 && card.w < 180 ? 'left' : 'center');
        m.layer = 2; m.color = ink; m.opacity = .9;
    }
    else if (id === 'face-portrait-agenda') {
        const event = agendaItems(cap, tick)[0], hasPhoto = card.elements.some(e => e.kind === 'image' && e.src.length > 0);
        const when = text(event ? eventWhen(event, tick) : '今日留白', 0, 0, Math.min(15, H * .36), 300);
        when.layer = 2; when.color = hasPhoto ? '#FFD29D' : s.accent;
        const topY = Math.min(H * .45, H - 14);
        const title = text(event?.title || '自在度过今天', 0, topY, Math.min(19, H * .43), 300, 'left', 'sans-serif', 1, Math.max(2, H - topY));
        title.layer = 2; title.color = hasPhoto ? '#FFFFFF' : s.ink;
    }
    return s;
}
function accentInk(color: string): string { const value = parseInt(color.slice(1), 16), light = ((value >> 16) * 299 + ((value >> 8) & 255) * 587 + (value & 255) * 114) / 1000; return light > 155 ? '#26312A' : '#FFFFFF'; }
