import { layoutTemplateText } from './TemplateTextLayout';
import { TemplateScene, TemplateMark } from './TemplateScene';
function cssColor(hex: string): string {
    if (hex.length === 9) {
        return 'rgba(' + parseInt(hex.slice(1, 3), 16) + ',' + parseInt(hex.slice(3, 5), 16) + ',' + parseInt(hex.slice(5, 7), 16) + ',' + (parseInt(hex.slice(7, 9), 16) / 255) + ')';
    }
    return hex;
}
function rounded(ctx: CanvasRenderingContext2D, m: TemplateMark): void {
    const r = Math.min(m.r, m.w / 2, m.h / 2);
    ctx.beginPath();
    ctx.moveTo(m.x + r, m.y);
    ctx.lineTo(m.x + m.w - r, m.y);
    ctx.quadraticCurveTo(m.x + m.w, m.y, m.x + m.w, m.y + r);
    ctx.lineTo(m.x + m.w, m.y + m.h - r);
    ctx.quadraticCurveTo(m.x + m.w, m.y + m.h, m.x + m.w - r, m.y + m.h);
    ctx.lineTo(m.x + r, m.y + m.h);
    ctx.quadraticCurveTo(m.x, m.y + m.h, m.x, m.y + m.h - r);
    ctx.lineTo(m.x, m.y + r);
    ctx.quadraticCurveTo(m.x, m.y, m.x + r, m.y);
    ctx.closePath();
}
function tracePath(ctx: CanvasRenderingContext2D, d: string): void {
    const tokens = d.match(/[MLQCZ]|-?\d+(?:\.\d+)?/g);
    if (!tokens) return;
    ctx.beginPath();
    let i = 0;
    while (i < tokens.length) {
        const cmd = tokens[i++];
        if (cmd === 'M') { ctx.moveTo(Number(tokens[i++]), Number(tokens[i++])); }
        else if (cmd === 'L') { ctx.lineTo(Number(tokens[i++]), Number(tokens[i++])); }
        else if (cmd === 'Q') { ctx.quadraticCurveTo(Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++])); }
        else if (cmd === 'C') { ctx.bezierCurveTo(Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++]), Number(tokens[i++])); }
        else if (cmd === 'Z') { ctx.closePath(); }
    }
}
export function paintTemplate(ctx: CanvasRenderingContext2D, scene: TemplateScene, width: number, height: number, layer: number, fill: boolean): void {
    ctx.clearRect(0, 0, width, height);
    ctx.save();
    if (layer === 0 && !fill && scene.surface) {
        ctx.fillStyle = scene.background;
        ctx.fillRect(0, 0, width, height);
    }
    const scale = Math.min(width / scene.width, height / scene.height);
    const padX = Math.max(0, (width / scale - scene.width) / 2) + 2;
    const padY = Math.max(0, (height / scale - scene.height) / 2) + 2;
    ctx.translate((width - scene.width * scale) / 2, (height - scene.height * scale) / 2);
    ctx.scale(scale, scale);
    for (const m of scene.marks) {
        if (m.layer !== layer || m.kind === 'image')
            continue;
        ctx.save();
        if (m.clipW > 0 && m.clipH > 0) {
            ctx.beginPath();
            ctx.rect(m.clipX, m.clipY, m.clipW, m.clipH);
            ctx.clip();
        }
        ctx.globalAlpha = m.opacity;
        if (m.angle) {
            ctx.translate(m.x + m.w / 2, m.y + m.h / 2);
            ctx.rotate(m.angle * Math.PI / 180);
            ctx.translate(-m.x - m.w / 2, -m.y - m.h / 2);
        }
        if (m.shadowBlur > 0) {
            ctx.shadowBlur = m.shadowBlur * scale;
            ctx.shadowOffsetY = m.shadowY * scale;
            ctx.shadowColor = cssColor(m.shadowColor || '#00000055');
        }
        ctx.fillStyle = cssColor(m.color);
        ctx.strokeStyle = cssColor(m.color);
        ctx.lineWidth = m.stroke;
        ctx.lineCap = 'round';
        ctx.lineJoin = 'round';
        if (m.end) {
            if (m.radial) {
                const cx = m.x + m.w * m.fx, cy = m.y + m.h * m.fy, rad = Math.max(1, Math.max(m.w, m.h) * 0.65);
                const rg = ctx.createRadialGradient(cx, cy, 0, cx, cy, rad);
                rg.addColorStop(0, cssColor(m.color));
                rg.addColorStop(1, cssColor(m.end));
                ctx.fillStyle = rg;
            }
            else {
                const verticalFade = m.color.length === 9 || m.end.length === 9;
                const gradient = verticalFade
                    ? ctx.createLinearGradient(m.x, m.y, m.x, m.y + m.h)
                    : ctx.createLinearGradient(m.x, m.y, m.x + m.w, m.y + m.h);
                gradient.addColorStop(0, cssColor(m.color));
                gradient.addColorStop(1, cssColor(m.end));
                ctx.fillStyle = gradient;
            }
        }
        if (m.kind === 'rect') {
            if (m.r <= 0) {
                if (m.stroke > 0) ctx.strokeRect(m.x, m.y, m.w, m.h);
                else {
                    let rx = m.x, ry = m.y, rw = m.w, rh = m.h;
                    if (!m.angle) {
                        if (m.x <= 0.5) { rx -= padX; rw += padX; }
                        if (m.x + m.w >= scene.width - 0.5) { rw += padX; }
                        if (m.y <= 0.5) { ry -= padY; rh += padY; }
                        if (m.y + m.h >= scene.height - 0.5) { rh += padY; }
                    }
                    ctx.fillRect(rx, ry, rw, rh);
                }
            } else {
                rounded(ctx, m);
                if (m.stroke > 0) ctx.stroke();
                else ctx.fill();
            }
        }
        else if (m.kind === 'circle') {
            ctx.beginPath();
            ctx.ellipse(m.x + m.w / 2, m.y + m.h / 2, m.w / 2, m.h / 2, 0, 0, Math.PI * 2);
            if (m.stroke > 0)
                ctx.stroke();
            else
                ctx.fill();
        }
        else if (m.kind === 'path' && m.path) {
            tracePath(ctx, m.path);
            if (m.stroke > 0)
                ctx.stroke();
            else
                ctx.fill();
        }
        else if (m.kind === 'arc') {
            ctx.beginPath();
            ctx.arc(m.x, m.y, m.r, m.start * Math.PI / 180, (m.start + m.sweep) * Math.PI / 180);
            ctx.stroke();
        }
        else if (m.kind === 'line') {
            ctx.beginPath();
            ctx.moveTo(m.x, m.y);
            ctx.lineTo(m.w, m.h);
            ctx.stroke();
        }
        else if (m.kind === 'text') {
            const family = m.font === 'digits' ? 'TemplateDigits' : m.font;
            const wt = m.font === 'digits' ? '' : Math.max(100, Math.min(900, Math.round(m.weight || 400))) + ' ';
            ctx.textBaseline = 'top';
            ctx.textAlign = m.align === 'center' ? 'center' : m.align === 'right' ? 'right' : 'left';
            ctx.beginPath();
            ctx.rect(m.x, m.y, m.w, m.h);
            ctx.clip();
            const layout = layoutTemplateText(m, (value: string, size: number): number => { ctx.font = wt + size + 'vp ' + family; return ctx.measureText(value).width; });
            ctx.font = wt + layout.fontSize + 'vp ' + family;
            layout.lines.forEach((value: string, index: number) => { ctx.fillText(value, m.x + (m.align === 'center' ? m.w / 2 : m.align === 'right' ? m.w : 0), m.y + index * layout.lineHeight, m.w); });
        }
        ctx.restore();
    }
    ctx.restore();
}
