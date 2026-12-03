import { TemplateScene, TemplateMark, copyTemplateMark } from './TemplateSceneTypes';
import { offsetTemplatePath } from './TemplateGeometry';
import { drawAppleWatchHands } from './TemplateHorology';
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
import { clockOffset, clockCity, lunarReading } from './TimeCapabilities';
/** A face's data slots use its typography and color roles, not miniature standalone widgets. */
export function compositionScene(card: FridgeCard, tick: number): TemplateScene | undefined {
    const composition=compositionDefinition(card.template?.id??'');
    if(composition){
      const layout=compositionLayout(composition,card.w/card.h),out=new TemplateScene(),caps=cardCapabilities(card),colors=compositionColors(composition.id,card.template?.palette??'').slice();
      const hasPaper=/^#[0-9A-Fa-f]{6}$/.test(card.paper),hasInk=/^#[0-9A-Fa-f]{6}$/.test(card.ink);
      if(hasPaper)colors[0]=card.paper;
      if(hasInk)colors[1]=card.ink;
      else if(hasPaper){const cBg=accentInk(colors[0]),cInk=accentInk(colors[1]);if(cBg===cInk)colors[1]=cBg;}
      out.width=layout.width;out.height=layout.height;out.background=colors[0];out.ink=colors[1];out.accent=colors[2];
      layout.slots.forEach((slot,index)=>{
        const item=new FridgeCard();item.template=copyCardTemplate(card.template,false);item.template!.id=slot.id;item.template!.sources=undefined;item.capability=caps[index]??{k:slot.kind};item.elements=card.elements;item.paper=card.paper;item.ink=card.ink;item.w=slot.w;item.h=slot.h;
        const scene=compositionScene(item,tick);if(!scene)return;const scale=slot.w/scene.width;
        for(const mark of scene.marks){const m=copyTemplateMark(mark);m.x=slot.x+m.x*scale;m.y=slot.y+m.y*scale;
          if(m.kind==='line'){m.w=slot.x+m.w*scale;m.h=slot.y+m.h*scale;}
          else if(m.kind==='path'){m.path=offsetTemplatePath(m.path,slot.x,slot.y,scale);m.w*=scale;m.h*=scale;}
          else{m.w*=scale;m.h*=scale;}
          m.r*=scale;m.size*=scale;m.stroke*=scale;m.shadowBlur*=scale;m.shadowY*=scale;out.marks.push(m);
        }
      });return out;
    }
    const id = card.template?.id ?? '', slot = compositionSlot(id), face = compositionOwner(id);
    if (!slot || !face)
        return undefined;
    const s = new TemplateScene(), colors = compositionColors(face.id, card.template?.palette ?? '').slice();
    const hasPaper = /^#[0-9A-Fa-f]{6}$/.test(card.paper), hasInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
    if (hasPaper) colors[0] = card.paper;
    if (hasInk) colors[1] = card.ink;
    else if (hasPaper) { const cBg = accentInk(colors[0]), cInk = accentInk(colors[1]); if (cBg === cInk) colors[1] = cBg; }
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
        if (H > 200) {
            ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => { text(v, i * 43, 14, 20, 40, 'center'); });
            calendarCells(now).forEach((day, i) => { if (!day)
                return; const x = i % 7 * 43, y = 60 + Math.floor(i / 7) * 44; if (day === now.getDate())
                rect(x + 2, y - 2, 36, 36, s.accent, 18); const m = text(String(day), x, y, 24, 40, 'center'); if (day === now.getDate())
                m.color = accentInk(s.accent); });
        }
        else {
            ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => { const x = i * 43, d = new Date(now); d.setDate(now.getDate() - now.getDay() + i); if (i === now.getDay())
                rect(x + 1, 14, 37, H - 20, s.accent, 18); const a = text(v, x, 24, 14, 39, 'center'), b = text(String(d.getDate()), x, 58, 25, 39, 'center', 'digits'); if (i === now.getDay()) {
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
        text((cap.city ?? '').trim() || clockCity(cap.zone ?? 'Asia/Shanghai'), 22, 17, 13, wide ? 125 : 155);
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
        const bloom = rect(0, 0, wide ? 196 : 300, wide ? 150 : 210, s.ink + '24', 0);
        bloom.end = s.background + '00'; bloom.radial = true; bloom.fx = wide ? 0.36 : 0.48; bloom.fy = wide ? 0.52 : 0.42;
        const head = text(date + ' · ' + week, wide ? 18 : 22, wide ? 18 : 22, wide ? 11.5 : 13, wide ? 148 : 256);
        head.weight = 600; head.color = s.accent; head.opacity = .9;
        const main = text(hh + ':' + mm, wide ? 16 : 20, wide ? 40 : 48, wide ? 64 : 90, wide ? 152 : 260, 'left', 'sans-serif');
        main.weight = 700; main.shadowBlur = 14; main.shadowY = 0; main.shadowColor = s.ink + '68';
    }
    else if (id === 'face-night-agenda') {
        const bar = rect(2, H > 120 ? 18 : 10, 4.5, H - (H > 120 ? 36 : 20), s.accent, 2.2);
        bar.shadowBlur = 6; bar.shadowColor = s.accent + '88';
        const event = agendaItems(cap, tick)[0];
        const when = text(event ? eventWhen(event, tick) : '接下来', 18, H > 120 ? 16 : 8, H > 120 ? 24 : 13, 276);
        when.color = s.accent; when.weight = 600;
        const title = text(event?.title || '今晚暂无日程', 18, H > 120 ? 56 : 30, H > 120 ? 34 : 22, 276, 'left', 'sans-serif', H > 120 ? 2 : 1, H > 120 ? 96 : 30);
        title.weight = 600;
    }
    else if (id === 'face-night-battery') {
        const value = Number.isFinite(cap.percent) && (cap.percent ?? -1) >= 0 ? Math.min(100, cap.percent!) : null, label = value === null ? '—' : String(value);
        if (H > 65) {
            const r = Math.min(30, H * .34), cy = H / 2;
            arc(38, cy, r, 0, 360, s.ink, 7).opacity = .2;
            const ring = arc(38, cy, r, -90, Math.max(4, (value ?? 0) * 3.6), s.accent, 7);
            ring.shadowBlur = 6; ring.shadowColor = s.accent + '88';
            const num = text(label + (value === null ? '' : '%'), 88, cy - 22, 38, 204, 'left', 'sans-serif');
            num.weight = 700;
        }
        else {
            const cy = H / 2, r = Math.min(16, H * .34);
            arc(20, cy, r, 0, 360, s.ink, 4.4).opacity = .22;
            const ring = arc(20, cy, r, -90, Math.max(4, (value ?? 0) * 3.6), s.accent, 4.4);
            ring.shadowBlur = 5; ring.shadowColor = s.accent + '88';
            const st = text(cap.charging ? '正在充电' : '本机电量', 48, cy - 9, 15, 134);
            st.weight = 500; st.opacity = .84;
            const pct = text(value === null ? '—' : value + '%', 190, cy - 13, 22, 106, 'right', 'sans-serif');
            pct.weight = 700; pct.color = s.accent;
        }
    }
    else if (id === 'face-duo-clock') {
        const cx = wide ? 78 : 76, cy = wide ? 75 : 74, r = wide ? 58 : 52, hs = wide ? .54 : .48;
        const glow = rect(cx - r - 12, cy - r - 12, (r + 12) * 2, (r + 12) * 2, s.ink + '14', r + 12);
        glow.end = s.background + '00'; glow.radial = true;
        for (let i = 0; i < 60; i++) {
            const a = i * Math.PI / 30, major = i % 5 === 0, inner = r - (major ? 6.5 : 3);
            const tk = mark('line', cx + Math.sin(a) * inner, cy - Math.cos(a) * inner, cx + Math.sin(a) * r, cy - Math.cos(a) * r, i === 0 ? s.accent : s.ink);
            tk.stroke = major ? 1.5 : .55; tk.opacity = major ? .9 : .32;
        }
        [[0, '12'], [3, '3'], [6, '6'], [9, '9']].forEach((pair) => {
            const idx = pair[0] as number, lbl = pair[1] as string, a = idx * Math.PI / 6, nr = r * .71;
            const n = text(lbl, cx + Math.sin(a) * nr - 14, cy - Math.cos(a) * nr - 7, wide ? 12.5 : 11.5, 28, 'center');
            n.weight = 600;
        });
        const lightSurface = accentInk(s.background) !== '#FFFFFF';
        drawAppleWatchHands(s, cx, cy, hour, min, lightSurface ? '#2E343B' : '#DCDFE6', lightSurface ? '#FAF6EE' : '#FFFFFF', s.accent, hs);
        if (!wide) {
            const wk = text(date + ' · ' + week, 144, 34, 12.5, 136); wk.weight = 600; wk.color = s.accent;
            const dg = text(hh + ':' + mm, 142, 56, 48, 138, 'left', 'sans-serif'); dg.weight = 700;
        }
    }
    else if (id === 'face-duo-countdown') {
        const left = cap.date && validDay(cap.date) ? daysLeftOf(cap.date, tick) : null, value = left === null ? '—' : String(Math.abs(left)), phase = left === null ? '天' : left < 0 ? '天前' : left === 0 ? '今天' : '天后';
        if (H > 150) {
            const ttl = text(cap.title || '倒数日', 8, 14, 32, 284, 'left', 'sans-serif', 2, 82); ttl.weight = 600; ttl.opacity = .86;
            const num = text(value, 8, 114, 124, 284, 'left', 'sans-serif'); num.weight = 700;
            const ph = text(phase, 8, H - 52, 30, 284); ph.color = s.accent; ph.weight = 600;
        }
        else {
            const ttl = text(cap.title || '倒数日', 0, 10, 26, 152); ttl.weight = 600; ttl.opacity = .82;
            const num = text(value, 154, 6, 34, 86, 'right', 'sans-serif'); num.weight = 700; num.color = s.accent;
            const ph = text(phase, 244, 13, 22, 56); ph.weight = 600; ph.color = s.accent;
        }
    }
    else if (id === 'face-duo-calendar') {
        const mTitle = text((now.getMonth() + 1) + '月', 6, 6, H > 260 ? 26 : 22, 160); mTitle.color = s.accent; mTitle.weight = 700;
        const headY = H > 260 ? 44 : 36, startY = H > 260 ? 74 : 58, rowStep = Math.min(34, (H - startY - 4) / 6);
        ['日', '一', '二', '三', '四', '五', '六'].forEach((v, i) => {
            const wMark = text(v, 4 + i * 42, headY, H > 260 ? 17 : 15, 38, 'center');
            wMark.weight = 600; wMark.opacity = .48;
        });
        calendarCells(now).forEach((d, i) => {
            if (!d) return;
            const col = i % 7, row = Math.floor(i / 7), x = 4 + col * 42, y = startY + row * rowStep;
            if (d === now.getDate()) {
                const pill = rect(x + 4, y - 2, 30, Math.min(28, rowStep * .92), s.accent, 15);
                pill.shadowBlur = 5; pill.shadowColor = s.accent + '66';
            }
            const cell = text(String(d), x, y, Math.min(19, rowStep * .72), 38, 'center', 'sans-serif');
            cell.weight = d === now.getDate() ? 700 : 500;
            if (d === now.getDate()) cell.color = accentInk(s.accent);
        });
    }
    else if (id === 'face-portrait-clock') {
        const photo = card.elements.find(e => e.kind === 'image' && e.src.length > 0), t = card.template!;
        if (photo) {
            const tempCard = new FridgeCard(); tempCard.w = 300; tempCard.h = H; tempCard.elements = card.elements; tempCard.template = copyCardTemplate(t, false); tempCard.template!.id = 'mix-portrait';
            const frame = portraitPhotoFrame(tempCard, photo), subject = photo.depthEnabled && !!photo.depthForeground, subjectMode = subject && t.photoMode !== 'photo', safeDepth = photoClockDepthAllowed(tempCard);
            if (subjectMode) {
                const fg = image(photo.depthForeground, frame.x, frame.y, frame.w, frame.h); fg.fit = 'contain'; fg.layer = safeDepth ? 3 : 1;
            }
            else {
                const bg = image(photo.src, frame.x, frame.y, frame.w, frame.h); bg.fit = t.photoFraming === 'cover' ? 'cover' : 'contain'; bg.layer = 1;
                if (subject && t.depth) {
                    const box = templateSubjectBox(photo, frame), fg = image(photo.depthForeground, box.x, box.y, box.w, box.h);
                    fg.fit = 'contain'; fg.layer = safeDepth ? 3 : 1;
                }
            }
            const scrim = rect(0, H - (wide ? 62 : 96), 300, wide ? 62 : 96, '#080B1000'); scrim.end = '#080B10CC'; scrim.layer = 2;
        }
        else {
            const aurora1 = rect(0, 0, 300, H, '#2D5A88', 0); aurora1.end = s.background + '00'; aurora1.radial = true; aurora1.fx = 0.25; aurora1.fy = 0.25;
            const aurora2 = rect(0, 0, 300, H, s.accent + '88', 0); aurora2.end = s.background + '00'; aurora2.radial = true; aurora2.fx = 0.72; aurora2.fy = 0.72;
            const hint = text('轻点选图 · 景深画报', wide ? 168 : 30, wide ? 66 : 158, wide ? 11 : 13, wide ? 116 : 240, 'center');
            hint.weight = 500; hint.opacity = .74;
        }
        const ink = t.clockInk || (photo ? '#FFFFFF' : s.ink);
        const clock = text(hh + ':' + mm, wide ? 18 : 20, wide ? 36 : 40, wide ? 54 : 76, wide ? 148 : 260, wide ? 'left' : 'center', 'sans-serif');
        clock.weight = 700; clock.layer = 2; clock.color = ink;
        if (photo) { clock.shadowBlur = 10; clock.shadowY = 2; clock.shadowColor = '#00000048'; }
    }
    else if (id === 'face-portrait-date') {
        const hasPhoto = card.elements.some(e => e.kind === 'image' && e.src.length > 0), ink = card.template?.clockInk || (hasPhoto ? '#FFFFFF' : s.ink);
        const m = text(date + ' · ' + week, 0, 0, Math.min(18, H / 1.2), 300, H < 36 && card.w < 180 ? 'left' : 'center');
        m.weight = 600; m.layer = 2; m.color = ink; m.opacity = .92;
        if (hasPhoto) { m.shadowBlur = 6; m.shadowY = 1; m.shadowColor = '#00000045'; }
    }
    else if (id === 'face-portrait-agenda') {
        const event = agendaItems(cap, tick)[0], hasPhoto = card.elements.some(e => e.kind === 'image' && e.src.length > 0);
        const bar = rect(2, H * .14, 4, H * .72, hasPhoto ? '#FFCC8A' : s.accent, 2); bar.layer = 2;
        const when = text(event ? eventWhen(event, tick) : '今日日程', 14, H * .10, Math.min(13, H * .28), 282);
        when.weight = 600; when.layer = 2; when.color = hasPhoto ? '#FFCC8A' : s.accent;
        const topY = Math.min(H * .46, H - 14);
        const title = text(event?.title || '自在度过今天', 14, topY, Math.min(17, H * .36), 282, 'left', 'sans-serif', 1, Math.max(2, H - topY - 2));
        title.weight = 600; title.layer = 2; title.color = hasPhoto ? '#FFFFFF' : s.ink;
        if (hasPhoto) { title.shadowBlur = 6; title.shadowY = 1; title.shadowColor = '#00000055'; }
    }
    return s;
}
function accentInk(color: string): string { const value = parseInt(color.slice(1), 16), light = ((value >> 16) * 299 + ((value >> 8) & 255) * 587 + (value & 255) * 114) / 1000; return light > 155 ? '#26312A' : '#FFFFFF'; }
