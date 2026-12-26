// أدوات مشتركة: الاتصال، الرسم، النوافذ، الرفع
import { SB_URL, SB_KEY } from './config.js';
import { ICONS } from './icons.js?v=2';

export const sb = window.supabase.createClient(SB_URL, SB_KEY);
export const S = { me: null, admin: false, staff: false, badge: {} };
export const $ = (s, r = document) => r.querySelector(s);
export const $$ = (s, r = document) => [...r.querySelectorAll(s)];
export const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
export const ic = n => `<svg class="ic" viewBox="0 0 256 256" aria-hidden="true">${ICONS[n] || ''}</svg>`;

const PA = 'M0 0C113.3 10.7 193.3 44 240 100C286.7 44 366.7 10.7 480 0V92C366.7 102.7 286.7 136 240 192C193.3 136 113.3 102.7 0 92Z';
const PB = 'M0 0C113.3 10.7 193.3 44 240 100C286.7 44 366.7 10.7 480 0V56C480 196 374 252 240 252C106 252 0 196 0 56Z';
/** شعار الورقات — المستوى من ٠ إلى ٤ */
export const mark = (lv = 4) => `<svg class="mark" viewBox="0 0 480 600" fill="currentColor" aria-hidden="true">${[0, 1, 2, 3].map(i =>
  `<path${4 - i > lv ? ' opacity=".25"' : ''} transform="translate(0 ${i * 116})" d="${i === 3 ? PB : PA}"/>`).join('')}</svg>`;
export const leaf = `<svg class="leaf" viewBox="0 0 480 100" preserveAspectRatio="none" aria-hidden="true"><path d="M0 0C113.3 10.7 193.3 44 240 100C286.7 44 366.7 10.7 480 0V101H0Z"/></svg>`;

export const SAFE = {
  SEPARATE_PREP: ['آمن للسيلياك', 'g', 4], SHARED_PREP: ['تحقّق قبل الطلب', 'a', 2], UNKNOWN: ['غير مؤكد', '', 0] };
export const safeTag = s => { const x = SAFE[s] || SAFE.UNKNOWN; return `<span class="tag ${x[1]}">${mark(x[2])}${x[0]}</span>`; };
export const EXP = { SAFE_NO_SYMPTOMS: ['آمن، بلا أعراض', 'g'], MILD_SYMPTOMS: ['أعراض خفيفة', 'a'], NOT_SAFE: ['غير آمن', 'r'] };
export const TYPE = { restaurant: 'مطعم', cafe: 'مقهى', bakery: 'مخبز' };
export const ROLE = { admin: 'مدير', moderator: 'مشرف', user: 'مستخدم' };

const BRAND = { 'البيك': 'albaik', 'هرفي': 'herfy', 'لوسين': 'lusin', 'بي إف تشانجز': 'pf-changs', 'شيك شاك': 'shake-shack', 'تكساس رود هاوس': 'texas-roadhouse' };
export const logoUrl = p => p?.logo_url || (BRAND[p?.name_ar?.trim()] ? `img/l_${BRAND[p.name_ar.trim()]}.webp` : '');
export const pic = (url, cls = '', icon = 'fork-knife') => url
  ? `<img class="logo ${cls}" src="${esc(url)}" alt="" loading="lazy">` : `<span class="logo ${cls}">${ic(icon)}</span>`;

export const date = (d, t) => d ? new Date(d).toLocaleString('ar-SA-u-ca-gregory-nu-latn', t
  ? { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' } : { day: 'numeric', month: 'short', year: 'numeric' }) : '—';
export const empty = (t, btn = '') => `<div class="empty">${mark(4)}<p>${t}</p>${btn}</div>`;

/** رسالة عربية واضحة بدل خطأ القاعدة الخام */
export function ar(e) {
  const m = String(e?.message || e || '');
  if (/row-level security|permission denied|ADMIN_ONLY/i.test(m)) return 'هذا الإجراء للمدير فقط، حسابك ما عنده الصلاحية';
  if (e?.code === '23505' || /duplicate key/.test(m)) return 'موجود من قبل';
  if (/Failed to fetch|NetworkError|Load failed/i.test(m)) return 'تعذّر الاتصال، تأكد من الإنترنت';
  if (/Invalid login/i.test(m)) return 'البريد أو كلمة المرور غير صحيحة';
  if (/JWT|not authenticated/i.test(m)) return 'انتهت الجلسة، سجّل دخولك من جديد';
  if (/exceeded the maximum|too large/i.test(m)) return 'الصورة كبيرة، اختر أصغر منها';
  if (/check constraint|invalid input/i.test(m)) return 'فيه خانة قيمتها غير صحيحة';
  if (/rate limit|only request this/i.test(m)) return 'انتظر دقيقة ثم جرّب مرة ثانية';
  return /[\u0600-\u06FF]/.test(m) ? m : 'ما تم الحفظ، جرّب مرة ثانية';
}
let tt;
export function toast(t, bad) {
  const x = $('#toast'), d = $('#dlg'); (d.open ? d : document.body).append(x);
  x.textContent = t; x.className = 'on' + (bad ? ' bad' : '');
  clearTimeout(tt); tt = setTimeout(() => x.className = '', bad ? 5000 : 2600);
}
/** ينفّذ طلب Supabase ويرمي عند الخطأ */
export async function q(p) { const r = await p; if (r.error) throw r.error; return r.data; }
export const rpc = (n, a) => q(sb.rpc(n, a));
/** تحديث يتأكد أن صفًا تغيّر فعلًا، لأن الصلاحيات ترفض بصمت */
export async function upd(table, id, v) {
  const r = await q(sb.from(table).update(v).eq('id', id).select('id'));
  if (!r.length) throw new Error('row-level security');
}
export async function del(table, id) {
  const r = await q(sb.from(table).delete().eq('id', id).select('id'));
  if (!r.length) throw new Error('row-level security');
}

/** نافذة نموذج: ترجع القيم أو null */
export function form({ title, body = '', ok = 'حفظ', red, no = 'إلغاء', on, submit }) {
  const d = $('#dlg');
  return new Promise(res => {
    let out = null;
    d.innerHTML = `<form method="dialog"><h2 id="dlgt">${title}</h2>${body}<div class="foot">
      <button class="btn ${red ? 'red' : ''}" value="ok">${ok}</button><button class="btn line" type="button" data-x>${no}</button></div></form>`;
    const f = $('form', d);
    $('[data-x]', d).onclick = () => d.close();
    f.onsubmit = async e => {
      e.preventDefault();
      const v = Object.fromEntries(new FormData(f)); $$('input[type=checkbox]', f).forEach(c => v[c.name] = c.checked);
      const b = $('.foot .btn', f); b.disabled = true;
      try { if (submit) await submit(v, f); out = v; d.close(); } catch (x) { toast(ar(x), 1); } finally { b.disabled = false; }
    };
    d.onclose = () => { document.body.append($('#toast')); d.innerHTML = ''; res(out); };
    d.showModal(); on?.(f);
  });
}
export const ask = (title, text, ok, red) => form({ title, body: `<p>${text}</p>`, ok, red });

/** تصغير الصورة قبل الرفع؛ crop يقصها على المقاس */
async function shrink(file, w, h, crop) {
  const u = URL.createObjectURL(file), im = new Image(); im.src = u;
  try { await im.decode(); } catch { throw new Error('الملف ما هو صورة مدعومة'); }
  let sw = im.naturalWidth, sh = im.naturalHeight, sx = 0, sy = 0, dw, dh;
  if (crop) { const r = w / h; if (sw / sh > r) { sx = (sw - sh * r) / 2; sw = sh * r; } else { sy = (sh - sw / r) / 2; sh = sw / r; } dw = w; dh = h; }
  else { const k = Math.min(1, w / sw, h / sh); dw = Math.round(sw * k); dh = Math.round(sh * k); }
  const c = document.createElement('canvas'); c.width = dw; c.height = dh;
  const x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, dw, dh); x.drawImage(im, sx, sy, sw, sh, 0, 0, dw, dh);
  URL.revokeObjectURL(u);
  return new Promise(r => c.toBlob(r, 'image/jpeg', .88));
}
/** يختار صورة ويرفعها ويرجع رابطها */
export function upload({ bucket, folder, w = 1200, h = 1200, crop }) {
  return new Promise((res, rej) => {
    const i = document.createElement('input'); i.type = 'file'; i.accept = 'image/*';
    i.oncancel = () => res(null);
    i.onchange = async () => {
      try {
        if (!i.files[0]) return res(null);
        toast('جارِ رفع الصورة…');
        const n = `${folder}/${crypto.randomUUID()}.jpg`;
        await q(sb.storage.from(bucket).upload(n, await shrink(i.files[0], w, h, crop), { contentType: 'image/jpeg', cacheControl: '31536000' }));
        res(sb.storage.from(bucket).getPublicUrl(n).data.publicUrl);
      } catch (e) { rej(e); }
    };
    i.click();
  });
}
export const opts = (o, v) => o.map(([k, t]) => `<option value="${esc(k)}"${String(k) === String(v ?? '') ? ' selected' : ''}>${esc(t)}</option>`).join('');
export const fld = (label, name, v = '', a = '') => `<label class="f"><span>${label}</span><input name="${name}" value="${esc(v)}" ${a}></label>`;
export const area = (label, name, v = '', a = '') => `<label class="f full"><span>${label}</span><textarea name="${name}" ${a}>${esc(v)}</textarea></label>`;
export const sel = (label, name, o, v, a = '') => `<label class="f"><span>${label}</span><select name="${name}" ${a}>${opts(o, v)}</select></label>`;
export const sw = (label, name, v, a = '') => `<label class="sw"><span>${label}</span><input type="checkbox" name="${name}" ${v ? 'checked' : ''} ${a}></label>`;
export const chips = (o, v, act) => `<div class="chips">${o.map(([k, t, n]) => `<button class="chip" data-act="${act}" data-v="${esc(k)}" aria-pressed="${k === v}">${esc(t)}${n != null ? ` <span>${n}</span>` : ''}</button>`).join('')}</div>`;
export const norm = s => String(s ?? '').toLowerCase().replace(/[ً-ْـ]/g, '').replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي');
