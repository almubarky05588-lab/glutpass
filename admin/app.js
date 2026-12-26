// لوحة تحكم GlutPass
import { sb, S, $, $$, esc, ic, mark, leaf, SAFE, safeTag, EXP, TYPE, ROLE, logoUrl, pic, date, empty, ar, toast, q, rpc, upd, del,
  form, ask, upload, opts, fld, area, sel, sw, chips, norm } from './core.js?v=2';

/* ───────── التنقل ───────── */
const NAV = [
  ['home', 'الرئيسية', 'house'], ['places', 'الأماكن', 'storefront'], ['review', 'المراجعة', 'flag'], ['votes', 'التجارب', 'star'],
  ['notif', 'الإشعارات', 'bell', 1], ['ads', 'الإعلانات', 'megaphone-simple', 1], ['users', 'المستخدمون', 'users-three'],
  ['look', 'واجهة التطبيق', 'palette', 1], ['tips', 'نصيحة المجتمع', 'lightbulb-filament'], ['cities', 'المدن', 'map-pin', 1],
  ['words', 'الكلمات المحظورة', 'prohibit', 1], ['log', 'سجل التغييرات', 'clock-counter-clockwise'], ['settings', 'الإعدادات', 'gear-six']];
const nav = () => NAV.filter(n => !n[3] || S.admin);
const VIEW = {}, ACT = {};
let cur = [], state = {};
const go = h => { if (location.hash === '#/' + h) render(); else location.hash = '/' + h; };
const loader = `<div class="load">${mark()}</div>`;
const head = (t, right = '', back) => `<div class="top">${back ? `<a class="icb" href="#/${back}" aria-label="رجوع">${ic('caret-right')}</a>` : ''}<h1>${t}</h1>${right}</div>`;
const add = (act, t) => `<button class="btn sm" data-act="${act}">${ic('plus')}${t}</button>`;

function shell() {
  $('#root').innerHTML = `<div id="app"><aside><a class="brand" href="#/home">${mark()}GlutPass</a><nav id="side" aria-label="الأقسام"></nav></aside>
    <main id="v"></main><nav class="tabs" id="tabs" aria-label="التنقل"></nav></div>`;
}
function marks() {
  const at = cur[0] === 'place' || cur[0] === 'unbacked' ? 'places' : cur[0] === 'user' ? 'users' : cur[0];
  const dot = k => S.badge[k] ? `<span class="dot">${S.badge[k]}</span>` : '';
  const a = (k, t, i) => `<a href="#/${k}" ${at === k ? 'aria-current="page"' : ''}>${ic(at === k && 'house storefront bell flag star squares-four'.includes(i) ? i + '-fill' : i)}${t}${dot(k)}</a>`;
  $('#side').innerHTML = nav().map(n => a(...n)).join('');
  const main = ['home', 'places', 'review', S.admin ? 'notif' : 'votes'];
  $('#tabs').innerHTML = main.map(k => a(...NAV.find(n => n[0] === k))).join('') +
    `<a href="#/more" ${main.includes(at) ? '' : 'aria-current="page"'}>${ic('squares-four')}المزيد</a>`;
}
let turn = 0;
async function render(keep) {
  cur = (location.hash.slice(2) || 'home').split('/').map(decodeURIComponent);
  const n = NAV.find(x => x[0] === cur[0]);
  if (!VIEW[cur[0]] || (n?.[3] && !S.admin)) cur = ['home'];
  marks();
  const t = ++turn, v = $('#v'), y = scrollY;
  if (keep !== true) v.innerHTML = loader;
  try {
    const h = await VIEW[cur[0]](cur[1]);
    if (t !== turn) return;
    v.innerHTML = h; scrollTo(0, keep === true ? y : 0); AFTER[cur[0]]?.();
    const c = $('.chip[aria-pressed=true]', v); if (c) c.scrollIntoView({ inline: 'center', block: 'nearest' });
  } catch (e) {
    if (t === turn) v.innerHTML = empty(esc(ar(e)), `<button class="btn soft" data-act="reload">إعادة المحاولة</button>`);
  }
}
const AFTER = {};
const again = () => render(true);
ACT.reload = () => render();
ACT.hard = () => location.reload();
async function badges() {
  const o = await rpc('admin_overview');
  S.badge = { review: o.pending + o.reports }; S.over = o; return o;
}
document.addEventListener('click', async e => {
  const b = e.target.closest('[data-act]'); if (!b || b.disabled) return;
  const f = ACT[b.dataset.act]; if (!f) return;
  b.disabled = true;
  try { await f(b.dataset, b); } catch (x) { toast(ar(x), 1); } finally { b.disabled = false; }
});
document.addEventListener('change', async e => {
  const f = ACT[e.target.dataset?.change]; if (!f) return;
  try { await f(e.target.dataset, e.target); } catch (x) { toast(ar(x), 1); if (e.target.type === 'checkbox') e.target.checked = !e.target.checked; }
});
document.addEventListener('input', e => { const f = ACT[e.target.dataset?.input]; if (f) f(e.target.dataset, e.target); });
addEventListener('hashchange', () => { state = {}; if (S.me) render(); });

VIEW.more = async () => head('المزيد') + `<div class="list">${nav().filter(n => !['home', 'places', 'review', S.admin ? 'notif' : 'votes'].includes(n[0])).map(n =>
  `<a class="li" href="#/${n[0]}"><span class="logo">${ic(n[2])}</span><span class="t"><b>${n[1]}</b></span>${ic('caret-left')}</a>`).join('')}</div>
  <div class="acts"><button class="btn line" data-act="out">${ic('sign-out')}تسجيل الخروج</button></div>`;
ACT.out = async () => { await sb.auth.signOut(); location.hash = ''; location.reload(); };

/* ───────── الرئيسية ───────── */
VIEW.home = async () => {
  const o = await badges(); marks();
  const L = n => o.safety?.[n] || 0;
  const bars = (k, t) => { const d = o.days || [], m = Math.max(1, ...d.map(x => x[k])), s = d.reduce((a, x) => a + x[k], 0);
    return `<div><div class="row"><b>${t}</b><span class="sp"></span><span class="muted">آخر 30 يوم: ${s}</span></div>
      <div class="bars" role="img" aria-label="${t} خلال 30 يومًا، المجموع ${s}">${d.map(x => `<i style="--h:${x[k] / m * 100}" title="${date(x.d)}: ${x[k]}"></i>`).join('')}</div>
      <div class="row muted"><span>${date(d[0]?.d)}</span><span class="sp"></span><span>اليوم</span></div></div>`; };
  const todo = [
    o.pending && ['a', 'storefront', `أماكن تنتظر موافقتك: ${o.pending}`, 'review'],
    o.reports && ['r', 'flag', `بلاغات مفتوحة: ${o.reports}`, 'review/reports'],
    o.unbacked && ['a', 'warning', `أطباق لها مستوى أمان بدون أي تجربة: ${o.unbacked}`, 'unbacked']].filter(Boolean);
  const Q = [['newPlace', 'storefront', 'أضف مكان'], S.admin && ['newPush', 'bell', 'أرسل إشعار'], S.admin && ['newBanner', 'megaphone-simple', 'أضف إعلان']].filter(Boolean);
  return `<div class="hero"><div><h1>هلا ${esc((S.me.full_name || '').split(' ')[0])}</h1><p>${o.devices} جهاز يستقبل إشعاراتك الحين</p></div>${leaf}</div>
  <div class="todo">${todo.map(t => `<a class="${t[0]}" href="#/${t[3]}">${ic(t[1])}<span class="sp">${t[2]}</span>${ic('caret-left')}</a>`).join('') || `<a class="g" href="#/review">${ic('check-circle')}<span class="sp">ما فيه شي ينتظر مراجعتك</span></a>`}</div>
  <div class="nums">${[['places', o.places, 'مكان منشور'], ['places', o.dishes, 'طبق'], ['votes', o.votes, 'تجربة'], ['users', o.users, `مستخدم، منهم ${o.celiac} سيلياك`]].map(x =>
    `<a href="#/${x[0]}"><div class="big">${x[1]}</div><span class="muted">${x[2]}</span></a>`).join('')}</div>
  <div class="acts sec">${Q.map(x => `<button class="btn soft" data-act="${x[0]}">${ic(x[1])}${x[2]}</button>`).join('')}</div>
  <section class="sec"><h2 style="margin-bottom:12px">مستوى أمان الأماكن</h2><div class="meters">${['SEPARATE_PREP', 'SHARED_PREP', 'UNKNOWN'].map(s =>
    `<div style="color:var(--${s === 'SEPARATE_PREP' ? 'green' : s === 'SHARED_PREP' ? 'amber' : 'grey'})">${mark(SAFE[s][2])}<b>${SAFE[s][0]}</b><span class="big">${L(s)}</span></div>`).join('')}</div></section>
  <section class="sec charts">${bars('v', 'التجارب')}${bars('u', 'المسجّلون الجدد')}</section>`;
};

/* ───────── الأماكن ───────── */
const PCOL = 'id,name_ar,name_en,cuisine,branch_label,short_note,city,place_type,logo_url,status,computed_safety_status,override_safety_status,override_reason,effective_safety_status,safe_experience_pct,safety_votes_count,dishes_count,avg_rating,ratings_count,lat,lng,created_at,submitted_by';
const PF = [['all', 'المنشورة'], ['SEPARATE_PREP', 'آمن'], ['SHARED_PREP', 'تحقّق'], ['UNKNOWN', 'غير مؤكد'], ['nologo', 'بلا شعار'], ['archived', 'المخفية']];
VIEW.places = async () => {
  S.places = await q(sb.from('places').select(PCOL).order('safety_votes_count', { ascending: false }).limit(1000));
  return head('الأماكن', add('newPlace', 'مكان')) + `<div class="stack"><label class="search">${ic('magnifying-glass')}<input type="search" placeholder="ابحث بالاسم أو المدينة" aria-label="بحث" data-input="pq" value="${esc(state.q || '')}"></label>
    <div id="pc"></div></div><div id="pl" style="margin-top:14px"></div>`;
};
const pHit = (p, f) => f === 'archived' ? p.status !== 'published' : p.status === 'published' && (f === 'all' || (f === 'nologo' ? !logoUrl(p) : p.effective_safety_status === f));
AFTER.places = () => {
  const f = state.f || 'all', s = norm(state.q);
  $('#pc').innerHTML = chips(PF.map(x => [...x, S.places.filter(p => pHit(p, x[0])).length]), f, 'pf');
  const L = S.places.filter(p => pHit(p, f) && (!s || norm([p.name_ar, p.name_en, p.city, p.cuisine].join(' ')).includes(s)));
  $('#pl').innerHTML = L.length ? `<div class="list">${L.map(p => `<a class="li" href="#/place/${p.id}">${pic(logoUrl(p))}<span class="t"><b>${esc(p.name_ar)}</b>
    <span class="muted">${esc([p.city, p.branch_label !== p.city && p.branch_label].filter(Boolean).join('، '))} · ${p.dishes_count} طبق · ${p.safety_votes_count} تجربة</span></span>${safeTag(p.effective_safety_status)}</a>`).join('')}</div>` : empty('ما فيه أماكن هنا');
};
ACT.pf = d => { state.f = d.v; AFTER.places(); };
ACT.pq = (d, e) => { state.q = e.value; AFTER.places(); };
const cityOpts = async v => { const c = await q(sb.from('cities').select('name_ar').order('sort_order').order('name_ar')); const l = c.map(x => x.name_ar); if (v && !l.includes(v)) l.unshift(v); return l.map(x => [x, x]); };
const placeBody = (p, cities) => `<div class="two">${fld('اسم المكان', 'name_ar', p.name_ar, 'required maxlength="80"')}${fld('الاسم بالإنجليزي', 'name_en', p.name_en, 'dir="ltr" maxlength="80"')}
  ${sel('النوع', 'place_type', Object.entries(TYPE), p.place_type)}${sel('المدينة', 'city', cities, p.city)}
  ${fld('نوع المطبخ', 'cuisine', p.cuisine, 'placeholder="برجر، آسيوي، ستيك"')}${fld('الفرع', 'branch_label', p.branch_label)}${area('ملاحظة تظهر في صفحة المكان', 'short_note', p.short_note)}</div>`;
const clean = (v, k) => Object.fromEntries(k.map(x => [x, String(v[x] ?? '').trim() || null]));
const PK = ['name_ar', 'name_en', 'place_type', 'city', 'cuisine', 'branch_label', 'short_note'];
ACT.newPlace = async () => {
  let id; const c = await cityOpts();
  await form({ title: 'مكان جديد', ok: 'إضافة', body: placeBody({ place_type: 'restaurant', city: c[0]?.[0] }, c), submit: async v => {
    const r = clean(v, PK);
    id = (await q(sb.from('places').insert({ ...r, slug: 'p-' + crypto.randomUUID().slice(0, 13), logo_letter: r.name_ar[0], status: 'published' }).select('id').single())).id; } });
  if (id) { toast('انضاف المكان، كمّل شعاره وأطباقه'); go('place/' + id); }
};
VIEW.place = async id => {
  const [p, D, V, L] = await Promise.all([q(sb.from('places').select(PCOL).eq('id', id).single()), q(sb.from('dishes').select('*').eq('place_id', id).order('status').order('name_ar')),
    q(sb.from('votes').select(VCOL).eq('place_id', id).order('created_at', { ascending: false }).limit(100)),
    q(sb.from('safety_audit_log').select('*,profiles(full_name)').eq('place_id', id).order('created_at', { ascending: false }).limit(20))]);
  const cities = await cityOpts(p.city); S.p = p; S.dishes = D; S.votes = V; const off = p.status !== 'published', o = p.override_safety_status;
  return head(esc(p.name_ar), '', 'places') + `
  ${off ? `<div class="note a" style="margin-bottom:18px">المكان مخفي عن التطبيق</div>` : ''}
  <div class="row wrap" style="gap:18px">${pic(logoUrl(p), 'lg')}<div class="stack" style="gap:8px;justify-items:start">
    ${safeTag(p.effective_safety_status)}<span class="muted">${p.safety_votes_count} تجربة${p.safe_experience_pct != null ? `، ${Math.round(p.safe_experience_pct)}% بلا أعراض` : ''}</span>
    <div class="acts" style="margin:0"><button class="btn soft sm" data-act="logo">${ic('upload-simple')}تغيير الشعار</button>${p.logo_url ? `<button class="btn line sm" data-act="nologo">حذف الشعار</button>` : ''}</div></div></div>
  <section class="sec"><h2 style="margin-bottom:12px">البيانات</h2><form id="pf" class="stack">${placeBody(p, cities)}<div><button class="btn">حفظ البيانات</button></div></form></section>
  <section class="sec"><h2 style="margin-bottom:4px">مستوى الأمان</h2><p class="muted" style="margin-bottom:12px">${o ? `محدد يدويًا: ${esc(p.override_reason || '')}` : 'محسوب من تجارب المستخدمين'}</p>
    <div class="acts" style="margin:0"><button class="btn soft" data-act="safety">${ic('pencil-simple')}تحديد يدوي</button>${o ? `<button class="btn line" data-act="autosafe">إرجاعه للتجارب</button>` : `<button class="btn line" data-act="recalc">إعادة الحساب من التجارب</button>`}</div></section>
  <section class="sec"><h2 style="margin-bottom:12px">الموقع على الخريطة</h2><p style="margin-bottom:12px">${p.lat != null ? `<a href="https://www.google.com/maps?q=${+p.lat},${+p.lng}" target="_blank" rel="noopener">افتح الموقع الحالي في خرائط قوقل</a>` : '<span class="muted">بدون موقع، فما يظهر على الخريطة</span>'}</p>
    <button class="btn soft" data-act="loc">${ic('map-pin')}${p.lat != null ? 'تغيير الموقع' : 'إضافة الموقع'}</button></section>
  <section class="sec"><div class="row"><h2 class="sp">الأطباق</h2>${add('dish', 'طبق')}</div>${D.length ? `<div class="list">${D.map(d => `<button class="li ${d.status !== 'published' ? 'off' : ''}" data-act="dish" data-id="${d.id}">${pic(d.image_url)}<span class="t"><b>${esc(d.name_ar)}</b>
    <span class="muted">${d.price != null ? +d.price + ' ريال · ' : ''}${d.safety_votes_count} تجربة${d.status !== 'published' ? ' · مخفي' : ''}</span></span>${safeTag(d.dish_safety_status)}</button>`).join('')}</div>` : empty('ما فيه أطباق لهذا المكان')}</section>
  <section class="sec"><h2 style="margin-bottom:12px">التجارب</h2>${V.length ? `<div class="list">${V.map(x => vote(x, 1)).join('')}</div>` : empty('ما فيه تجارب بعد')}</section>
  ${L.length ? `<section class="sec"><h2 style="margin-bottom:12px">سجل الأمان</h2><div class="list">${L.map(audit).join('')}</div></section>` : ''}
  <section class="sec"><div class="acts"><button class="btn line" data-act="hide">${ic(off ? 'eye' : 'eye-slash')}${off ? 'إظهار في التطبيق' : 'إخفاء من التطبيق'}</button>
    ${S.admin ? `<button class="btn red" data-act="delPlace">${ic('trash')}حذف نهائي</button>` : ''}</div></section>`;
};
AFTER.place = () => { $('#pf').onsubmit = async e => { e.preventDefault(); const b = $('.btn', e.target); b.disabled = true;
  try { await upd('places', S.p.id, clean(Object.fromEntries(new FormData(e.target)), PK)); toast('انحفظت البيانات'); again(); } catch (x) { toast(ar(x), 1); } b.disabled = false; }; };
ACT.logo = async () => { const u = await upload({ bucket: 'places', folder: 'logos', w: 512, h: 512 }); if (u) { await upd('places', S.p.id, { logo_url: u }); toast('تغيّر الشعار'); again(); } };
ACT.nologo = async () => { if (await ask('حذف الشعار؟', 'يرجع المكان لشعاره المدمج أو لصورة نوع الأكل.', 'حذف', 1)) { await upd('places', S.p.id, { logo_url: null }); again(); } };
ACT.hide = async () => { const off = S.p.status !== 'published';
  if (off || await ask('إخفاء المكان؟', 'يختفي من التطبيق وتبقى بياناته، وتقدر ترجعه متى ما تبي.', 'إخفاء')) { await upd('places', S.p.id, { status: off ? 'published' : 'archived' }); toast(off ? 'رجع المكان للتطبيق' : 'اختفى المكان من التطبيق'); again(); } };
const lvl = v => sel('المستوى', 'lv', Object.entries(SAFE).map(([k, x]) => [k, x[0]]), v);
ACT.safety = async () => { if (await form({ title: 'مستوى الأمان', body: `<p class="muted">يثبت على اختيارك ولا تغيّره التجارب. اختيار «آمن للسيلياك» يعتمد عليه مرضى، فتأكد من المطعم قبله.</p>${lvl(S.p.effective_safety_status)}${area('السبب', 'why', S.p.override_reason, 'required')}`,
  submit: v => { if (!v.why.trim()) throw new Error('اكتب السبب'); return upd('places', S.p.id, { override_safety_status: v.lv, override_reason: v.why.trim(), override_by: S.me.id }); } })) { toast('تغيّر مستوى الأمان'); again(); } };
ACT.autosafe = async () => { await upd('places', S.p.id, { override_safety_status: null, override_reason: null, override_by: null }); await rpc('admin_recompute', { p_place: S.p.id }); toast('صار محسوبًا من التجارب'); again(); };
ACT.recalc = async () => { if (await ask('إعادة الحساب؟', 'يُحسب المستوى من التجارب الموجودة فقط. المكان اللي تجاربه قليلة يصير «غير مؤكد».', 'إعادة الحساب')) { await rpc('admin_recompute', { p_place: S.p.id }); toast('انحسب من جديد'); again(); } };
ACT.loc = async () => { if (await form({ title: 'موقع المكان', body: `<p class="muted">في خرائط قوقل اضغط مطوّلًا على المكان وانسخ الإحداثيات، أو الصق رابطًا كاملًا فيه إحداثيات.</p>${fld('الإحداثيات أو الرابط', 'x', S.p.lat != null ? `${S.p.lat}, ${S.p.lng}` : '', 'dir="ltr" placeholder="24.7136, 46.6753"')}`,
  submit: v => { const s = v.x.trim(), m = s.match(/!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)/) || s.match(/(-?\d{1,2}\.\d+)\s*[,،]\s*(-?\d{1,3}\.\d+)/); if (s && !m) throw new Error('ما لقيت إحداثيات في النص، الرابط المختصر ما ينفع');
    return rpc('admin_set_location', { p_place: S.p.id, p_lat: m ? +m[1] : null, p_lng: m ? +m[2] : null }); } })) { toast('انحفظ الموقع'); again(); } };
ACT.delPlace = async () => { const x = await rpc('admin_delete_place', { p_place: S.p.id, p_confirm: false });
  if (await form({ title: 'حذف نهائي', ok: 'حذف نهائي', red: 1, body: `<p>ينحذف معه ${x.dishes} طبق و${x.votes} تجربة، وهو محفوظ عند ${x.saved} مستخدم. ما فيه رجعة.</p>${fld(`اكتب «${esc(x.name)}» للتأكيد`, 'n', '', 'autocomplete="off"')}`,
    submit: v => { if (v.n.trim() !== x.name.trim()) throw new Error('الاسم غير مطابق'); return rpc('admin_delete_place', { p_place: S.p.id, p_confirm: true }); } })) { toast('انحذف المكان'); go('places'); } };

/* الأطباق */
ACT.dish = async d => {
  const x = d.id ? S.dishes.find(y => y.id === d.id) : { place_id: S.p.id, dish_safety_status: 'UNKNOWN', status: 'published' }; let img = x.image_url, gone;
  const im = () => img ? `<img class="ban" style="aspect-ratio:1.6" src="${esc(img)}" alt="">` : `<span class="up">${ic('upload-simple')}أضف صورة الطبق</span>`;
  const r = await form({ title: d.id ? 'تعديل الطبق' : 'طبق جديد', on: f => {
    $('[data-pic]', f).onclick = async () => { try { const u = await upload({ bucket: 'places', folder: 'dishes', w: 1000, h: 1000 }); if (u) { img = u; $('[data-pic]', f).innerHTML = im(); } } catch (e) { toast(ar(e), 1); } };
    $('[data-nopic]', f).onclick = () => { img = null; $('[data-pic]', f).innerHTML = im(); };
    const k = $('[data-del]', f); if (k) k.onclick = () => { gone = 1; $('#dlg').close(); };
    const h = $('[data-re]', f); if (h) h.onclick = async () => { try { await rpc('admin_recompute', { p_dish: x.id }); $('#dlg').close(); toast('انحسب من التجارب'); again(); } catch (e) { toast(ar(e), 1); } };
  }, body: `<button type="button" data-pic aria-label="تغيير الصورة">${im()}</button><button type="button" class="btn line sm" data-nopic style="justify-self:start">بدون صورة</button>
    <div class="two">${fld('اسم الطبق', 'name_ar', x.name_ar, 'required maxlength="80"')}${fld('الاسم بالإنجليزي', 'name_en', x.name_en, 'dir="ltr"')}${fld('السعر بالريال', 'price', x.price, 'type="number" min="0" step="0.01" inputmode="decimal"')}${sel('مستوى الأمان', 'dish_safety_status', Object.entries(SAFE).map(([k, y]) => [k, y[0]]), x.dish_safety_status)}</div>
    <p class="muted">يتحدّث المستوى تلقائيًا مع كل تجربة جديدة على الطبق.</p>${sw('طبق موصى به', 'is_recommended', x.is_recommended)}${sw('ظاهر في التطبيق', 'on', x.status === 'published')}
    ${d.id ? `<div class="acts" style="margin:0"><button type="button" class="btn line sm" data-re>حساب الأمان من التجارب</button>${S.admin ? `<button type="button" class="btn red sm" data-del>حذف الطبق</button>` : ''}</div>` : ''}`,
    submit: async v => { const w = { ...clean(v, ['name_ar', 'name_en']), price: v.price === '' ? null : +v.price, dish_safety_status: v.dish_safety_status, is_recommended: v.is_recommended, status: v.on ? 'published' : 'archived', image_url: img };
      if (d.id) await upd('dishes', d.id, w); else await q(sb.from('dishes').insert({ ...w, place_id: x.place_id })); } });
  if (gone) { const i = await rpc('admin_delete_dish', { p_dish: x.id, p_confirm: false });
    if (await ask('حذف الطبق نهائيًا؟', `«${esc(i.name)}» ومعه ${i.votes} تجربة. ما فيه رجعة.`, 'حذف نهائي', 1)) { await rpc('admin_delete_dish', { p_dish: x.id, p_confirm: true }); toast('انحذف الطبق'); again(); } }
  else if (r) { toast('انحفظ الطبق'); again(); }
};
VIEW.unbacked = async () => {
  const [D, V] = await Promise.all([q(sb.from('dishes').select('*,places!inner(name_ar,status)').neq('dish_safety_status', 'UNKNOWN').eq('status', 'published').eq('places.status', 'published')), q(sb.from('votes').select('dish_id').eq('status', 'published').not('dish_id', 'is', null).limit(5000))]);
  const h = new Set(V.map(v => v.dish_id)); S.un = D.filter(d => !h.has(d.id));
  return head('أطباق بدون تجارب', '', 'home') + (S.un.length ? `<div class="note a" style="margin-bottom:16px">مستوى الأمان الظاهر لهذه الأطباق ما وراه أي تجربة مسجلة. راجعها مع المطعم، أو خلّها «غير مؤكد».</div>
    <div class="acts" style="margin-bottom:16px"><button class="btn" data-act="unall">خلّ الكل «غير مؤكد»</button></div><div class="list">${S.un.map(d => `<div class="li">${pic(d.image_url)}<a class="t" href="#/place/${d.place_id}" style="color:inherit;text-decoration:none"><b>${esc(d.name_ar)}</b><span class="muted">${esc(d.places.name_ar)}</span><div style="margin-top:6px">${safeTag(d.dish_safety_status)}</div></a>
    <button class="btn line sm" data-act="unone" data-id="${d.id}">غير مؤكد</button></div>`).join('')}</div>` : empty('كل الأطباق مستواها مبني على تجارب'));
};
ACT.unone = async d => { await rpc('admin_recompute', { p_dish: d.id }); again(); };
ACT.unall = async () => { if (await ask('تأكيد', `الأطباق (${S.un.length}) يصير مستواها «غير مؤكد» إلى أن تجيها تجارب.`, 'تأكيد')) { for (const d of S.un) await rpc('admin_recompute', { p_dish: d.id }); toast('تم'); again(); } };

/* ───────── التجارب ───────── */
const VCOL = '*,places(name_ar),dishes(name_ar),profiles!votes_user_id_fkey(id,full_name,avatar_url,is_celiac)';
const VS = { published: ['منشورة', 'g'], flagged: ['موقوفة لكلمة محظورة', 'a'], removed: ['مخفية', 'r'] };
const vote = (v, inPlace) => `<div class="li" style="align-items:flex-start">${pic(v.profiles?.avatar_url, 'r', 'user-circle')}<div class="t"><div class="row wrap" style="gap:6px 10px"><b>${esc(v.profiles?.full_name || 'مستخدم')}</b>${v.profiles?.is_celiac ? '<span class="tag g">سيلياك</span>' : ''}
  <span class="tag ${EXP[v.safety_experience][1]}">${EXP[v.safety_experience][0]}</span>${v.star_rating ? `<span class="tag">${v.star_rating} من 5</span>` : ''}${v.status !== 'published' ? `<span class="tag ${VS[v.status][1]}">${VS[v.status][0]}</span>` : ''}</div>
  <div class="muted">${inPlace ? '' : `<a href="#/place/${v.place_id}">${esc(v.places?.name_ar)}</a> · `}${v.dishes ? esc(v.dishes.name_ar) + ' · ' : ''}${date(v.created_at)}</div>${v.comment ? `<div class="q">${esc(v.comment)}</div>` : ''}
  <div class="acts">${v.status === 'published' ? `<button class="btn line sm" data-act="vs" data-id="${v.id}" data-v="removed">${ic('eye-slash')}إخفاء</button>` : `<button class="btn soft sm" data-act="vs" data-id="${v.id}" data-v="published">${ic('eye')}نشر</button>`}
  <button class="btn red sm" data-act="vd" data-id="${v.id}">${ic('trash')}حذف</button></div></div></div>`;
VIEW.votes = async () => {
  const f = state.f || 'all', n = state.n || 50; let r = sb.from('votes').select(VCOL).order('created_at', { ascending: false }).limit(n);
  if (VS[f]) r = r.eq('status', f); else if (f === 'bad') r = r.eq('safety_experience', 'NOT_SAFE'); else if (f === 'text') r = r.not('comment', 'is', null);
  const V = await q(r);
  return head('التجارب') + chips([['all', 'الكل'], ['bad', 'غير آمن'], ['text', 'فيها تعليق'], ['flagged', 'موقوفة'], ['removed', 'مخفية']], f, 'vf') +
    `<div style="margin-top:14px">${V.length ? `<div class="list">${V.map(v => vote(v)).join('')}</div>` : empty('ما فيه تجارب هنا')}</div>${V.length === n ? `<div class="acts"><button class="btn line" data-act="vmore">عرض أكثر</button></div>` : ''}`;
};
ACT.vf = d => { state = { f: d.v }; render(true); };
ACT.vmore = () => { state.n = (state.n || 50) + 50; again(); };
ACT.vs = async d => { await upd('votes', d.id, { status: d.v }); toast(d.v === 'published' ? 'انتشرت التجربة' : 'اختفت التجربة'); again(); };
ACT.vd = async d => { if (await ask('حذف التجربة نهائيًا؟', 'تنحذف من التطبيق ومن الحساب، وما فيه رجعة. الإخفاء يكفي غالبًا.', 'حذف نهائي', 1)) { await del('votes', d.id); toast('انحذفت'); again(); } };

/* ───────── المراجعة ───────── */
VIEW.review = async k => {
  const f = k || 'pending'; await badges(); marks();
  const o = S.over, h = head('المراجعة') + chips([['pending', 'أماكن جديدة', o.pending], ['reports', 'البلاغات', o.reports], ['done', 'سجل الإضافات'], ['closed', 'بلاغات مغلقة']], f, 'rf') + '<div style="margin-top:14px">';
  if (f === 'reports' || f === 'closed') {
    let r = sb.from('reports').select('*,places(name_ar),profiles!reports_reported_by_fkey(full_name)').order('created_at', { ascending: false }).limit(100);
    const R = S.reps = await q(f === 'reports' ? r.eq('status', 'open') : r.neq('status', 'open'));
    return h + (R.length ? `<div class="list">${R.map(x => `<div class="li"><div class="t"><div class="row wrap"><span class="tag r">${esc(x.reason)}</span><span class="tag">${{ vote: 'تجربة', place: 'مكان', photo: 'صورة', user: 'مستخدم' }[x.target_type]}</span>${f === 'closed' ? `<span class="tag g">${x.status === 'resolved' ? 'اختفى المحتوى' : 'تجاهلته'}</span>` : ''}</div>
      <div class="muted" style="margin-top:6px">${x.place_id ? `<a href="#/place/${x.place_id}">${esc(x.places?.name_ar)}</a> · ` : ''}${x.profiles ? 'من ' + esc(x.profiles.full_name) + ' · ' : ''}${date(x.created_at)}</div>${x.detail ? `<div class="q">${esc(x.detail)}</div>` : ''}
      ${f === 'reports' ? `<div class="acts">${['vote', 'place'].includes(x.target_type) ? `<button class="btn red sm" data-act="rh" data-id="${x.id}">إخفاء المحتوى</button>` : ''}<button class="btn line sm" data-act="ri" data-id="${x.id}">تجاهل البلاغ</button></div>` : ''}</div></div>`).join('')}</div>` : empty('ما فيه بلاغات')) + '</div>';
  }
  let r = sb.from('place_submissions').select('*,profiles!place_submissions_submitted_by_fkey(full_name)').order('created_at', { ascending: false }).limit(100);
  const L = await q(f === 'pending' ? r.eq('status', 'pending') : r.neq('status', 'pending'));
  return h + (L.length ? `<div class="list">${L.map(x => { const ds = Array.isArray(x.suggested_dishes_json) ? x.suggested_dishes_json.map(y => y.name) : x.suggested_dishes || [];
    return `<div class="li" style="align-items:flex-start">${pic(x.logo_url)}<div class="t"><b>${esc(x.name)}</b><div class="muted">${TYPE[x.place_type]} في ${esc(x.city)} · من ${esc(x.profiles?.full_name || 'مستخدم')} · ${date(x.created_at)}</div>
      <div class="row wrap" style="margin-top:8px"><span class="muted">اختار:</span>${safeTag(x.claimed_safety)}${f === 'done' ? `<span class="tag ${x.status === 'published' ? 'g' : 'r'}">${x.status === 'published' ? 'منشور' : 'مرفوض'}</span>` : ''}</div>
      ${x.note ? `<div class="q">${esc(x.note)}</div>` : ''}${ds.length ? `<div class="muted" style="margin-top:8px">الأطباق: ${esc(ds.join('، '))}</div>` : ''}${x.review_note ? `<div class="muted">سبب الرفض: ${esc(x.review_note)}</div>` : ''}
      <div class="acts">${f === 'pending' ? `<button class="btn sm" data-act="ok" data-id="${x.id}">${ic('check')}نشر</button><button class="btn red sm" data-act="no" data-id="${x.id}">رفض</button>` : x.resulting_place_id ? `<a class="btn line sm" style="text-decoration:none;color:inherit" href="#/place/${x.resulting_place_id}">فتح المكان</a>` : ''}
      ${x.lat != null ? `<a class="btn line sm" style="text-decoration:none;color:inherit" target="_blank" rel="noopener" href="https://www.google.com/maps?q=${+x.lat},${+x.lng}">الموقع</a>` : ''}</div></div></div>`; }).join('')}</div>` : empty(f === 'pending' ? 'ما فيه أماكن تنتظر' : 'ما فيه إضافات')) + '</div>';
};
ACT.rf = d => go('review/' + d.v);
ACT.ok = async d => { await rpc('approve_submission', { p_sub_id: d.id }); toast('انتشر المكان'); again(); };
ACT.no = async d => { if (await form({ title: 'رفض الإضافة', ok: 'رفض', red: 1, body: area('السبب', 'why', '', 'required'), submit: v => rpc('reject_submission', { p_sub_id: d.id, p_note: v.why.trim() }) })) { toast('انرفضت الإضافة'); again(); } };
const close = (id, status) => upd('reports', id, { status, resolved_by: S.me.id, resolved_at: new Date().toISOString() });
ACT.rh = async d => { const x = S.reps.find(r => r.id === d.id);
  if (await ask('إخفاء المحتوى؟', x.target_type === 'vote' ? 'تختفي التجربة من التطبيق ويتقفل البلاغ.' : 'يختفي المكان كاملًا من التطبيق ويتقفل البلاغ.', 'إخفاء', 1)) {
    if (x.target_type === 'vote') await upd('votes', x.target_id, { status: 'removed' }); else await upd('places', x.target_id, { status: 'archived' }); await close(d.id, 'resolved'); toast('اختفى المحتوى'); again(); } };
ACT.ri = async d => { const x = S.reps.find(r => r.id === d.id);
  if (x.target_type === 'vote') await q(sb.from('votes').update({ status: 'published' }).eq('id', x.target_id).eq('status', 'flagged')); await close(d.id, 'ignored'); toast('تقفل البلاغ'); again(); };

/* ───────── الإشعارات ───────── */
const NS = { draft: ['مسودة', ''], scheduled: ['مجدول', 'a'], sending: ['جارِ الإرسال', 'a'], sent: ['وصل', 'g'], failed: ['فشل', 'r'], cancelled: ['ملغى', 'r'] };
const AU = { all: 'الجميع', celiac_only: 'مصابو السيلياك', city: 'مدينة', saved_place: 'من حفظ مكانًا', voted_place: 'من قيّم مكانًا', user: 'مستخدم واحد' };
VIEW.notif = async () => {
  const f = state.f || 'mine';
  const [C, D, K, P] = await Promise.all([q(sb.from('notification_campaigns').select('*').eq('is_auto', f === 'auto').order('created_at', { ascending: false }).limit(60)), rpc('admin_devices'), keys('auto'), q(sb.from('places').select('id,name_ar,status').order('name_ar'))]);
  S.camps = C; S.pl = P; const act = D.filter(d => d.is_active), nm = id => P.find(p => p.id === id)?.name_ar;
  const who = c => c.audience_type === 'city' ? 'مدينة ' + c.audience_value : /place/.test(c.audience_type) ? AU[c.audience_type] + ': ' + (nm(c.audience_value) || '') : AU[c.audience_type];
  return head('الإشعارات', add('newPush', 'إشعار')) + `<p class="muted" style="margin-bottom:14px">${act.length} جهاز مفعّل: ${act.filter(d => d.platform === 'ios').length} آيفون و${act.filter(d => d.platform !== 'ios').length} أندرويد</p>` +
    chips([['mine', 'إشعاراتي'], ['auto', 'التلقائية'], ['dev', 'الأجهزة']], f, 'nf') + '<div style="margin-top:14px">' + (f === 'dev'
    ? (D.length ? `<div class="list">${D.map(d => `<div class="li ${d.is_active ? '' : 'off'}"><span class="logo">${ic('device-mobile')}</span><span class="t"><b>${esc(d.owner)}</b><span class="muted">${d.platform === 'ios' ? 'آيفون' : 'أندرويد'} · آخر ظهور ${date(d.last_seen_at)}</span></span>
      ${d.is_active ? `<button class="btn soft sm" data-act="ntest" data-id="${d.id}">تجربة</button>` : '<span class="tag">متوقف</span>'}</div>`).join('')}</div>` : empty('ما فيه أجهزة مسجلة'))
    : (f === 'auto' ? `<div style="margin-bottom:22px">${K.map(keyRow).join('')}</div>` : '') + (C.length ? `<div class="list">${C.map(c => { const s = NS[c.status], e = ['draft', 'scheduled', 'failed', 'cancelled'].includes(c.status);
      return `<div class="li"><div class="t"><div class="row"><b class="sp">${esc(c.title_ar)}</b><span class="tag ${s[1]}">${s[0]}</span></div><div>${esc(c.body_ar)}</div>
      <div class="muted">${esc(who(c))} · ${c.status === 'scheduled' ? 'يُرسل ' + date(c.scheduled_at, 1) : date(c.created_at, 1)}${c.status === 'sent' ? ` · وصل ${c.sent_count} وانفتح ${c.opened_count}` : ''}${c.failed_count ? ` · تعذّر على ${c.failed_count}` : ''}</div>
      <div class="acts">${e && !c.is_auto ? `<button class="btn sm" data-act="nsend" data-id="${c.id}">${ic('paper-plane-tilt')}إرسال الآن</button><button class="btn line sm" data-act="newPush" data-id="${c.id}">تعديل</button>` : ''}${c.status === 'scheduled' ? `<button class="btn line sm" data-act="ncancel" data-id="${c.id}">إلغاء الجدولة</button>` : ''}
      ${c.is_auto ? '' : `<button class="btn line sm" data-act="newPush" data-copy="1" data-id="${c.id}">نسخ</button>`}<button class="btn red sm" data-act="ndel" data-id="${c.id}">حذف</button></div></div></div>`; }).join('')}</div>` : empty(f === 'auto' ? 'ما انرسل إشعار تلقائي بعد' : 'ما أرسلت أي إشعار بعد'))) + '</div>';
};
ACT.nf = d => { state.f = d.v; again(); };
const fire = async b => { const { data, error } = await sb.functions.invoke('send-push', { body: b });
  if (error) { let m; try { m = (await error.context.json()).error; } catch {} throw new Error(m || 'تعذّر الإرسال'); } if (data?.error) throw new Error(data.error); return data; };
const told = r => toast(r.note || (r.sent ? `وصل ${r.sent} جهاز${r.failed ? `، وتعذّر على ${r.failed}` : ''}` : 'ما وصل لأي جهاز'), !r.sent);
ACT.ntest = async d => told(await fire({ test_device: d.id }));
ACT.nsend = async d => { const c = S.camps.find(x => x.id === d.id), n = await rpc('admin_push_reach', { p_type: c.audience_type, p_value: c.audience_value });
  if (await ask('إرسال الآن؟', `«${esc(c.title_ar)}» يوصل ${n} جهاز مباشرة.`, 'إرسال')) { try { told(await fire({ campaign_id: d.id })); } finally { again(); } } };
ACT.ncancel = async d => { await upd('notification_campaigns', d.id, { status: 'cancelled' }); toast('انلغت الجدولة'); again(); };
ACT.ndel = async d => { if (await ask('حذف الإشعار؟', 'ينحذف من السجل، واللي وصل للناس ما ينسحب.', 'حذف', 1)) { await del('notification_campaigns', d.id); again(); } };
const local = d => { const x = new Date(d); return new Date(x - x.getTimezoneOffset() * 6e4).toISOString().slice(0, 16); };
ACT.newPush = async d => {
  const c = d.id ? S.camps.find(x => x.id === d.id) : { audience_type: d.user ? 'user' : 'all', audience_value: d.user, deeplink_type: 'none' }, edit = d.id && !d.copy;
  const [P, city] = await Promise.all([q(sb.from('places').select('id,name_ar').eq('status', 'published').order('name_ar')), cityOpts()]), po = P.map(p => [p.id, p.name_ar]);
  const single = c.audience_type === 'user'; let mode, id;
  const val = v => single ? c.audience_value : v.audience_type === 'city' ? v.av_city : /place/.test(v.audience_type) ? v.av_place : null;
  const r = await form({ title: single ? `إشعار إلى ${esc(d.name || 'مستخدم')}` : edit ? 'تعديل الإشعار' : 'إشعار جديد', ok: 'حفظ', body: `<div class="push"><div class="app">${mark()}</div><div><b data-t></b><div data-b></div></div></div>
    ${fld('العنوان', 'title_ar', c.title_ar, 'required maxlength="60"')}${area('النص', 'body_ar', c.body_ar, 'required maxlength="180"')}
    ${single ? '' : `<div class="two">${sel('لمن؟', 'audience_type', Object.entries(AU).filter(x => x[0] !== 'user'), c.audience_type)}<div data-c>${sel('المدينة', 'av_city', city, c.audience_value)}</div><div data-p>${sel('المكان', 'av_place', po, c.audience_value)}</div></div><p class="muted" data-n></p>`}
    <div class="two">${sel('عند الضغط يفتح', 'deeplink_type', [['none', 'التطبيق'], ['place', 'صفحة مكان'], ['url', 'رابط']], c.deeplink_type)}<div data-lp>${sel('المكان', 'dl_place', po, c.deeplink_value)}</div><div data-lu>${fld('الرابط', 'dl_url', c.deeplink_type === 'url' ? c.deeplink_value : '', 'type="url" dir="ltr" placeholder="https://"')}</div></div>
    ${sel('متى؟', 'when', [['now', 'الآن'], ['later', 'في وقت محدد'], ['draft', 'أحفظه مسودة']], edit && c.status === 'scheduled' ? 'later' : 'now')}<div data-w>${fld('الوقت', 'at', local(c.scheduled_at || Date.now() + 36e5), 'type="datetime-local"')}</div>`,
    on: f => { const g = n => f.elements[n]?.value; let last;
      const sync = async () => { $('[data-t]', f).textContent = g('title_ar') || 'عنوان الإشعار'; $('[data-b]', f).textContent = g('body_ar') || 'نص الإشعار يظهر هنا';
        const a = g('audience_type'), l = g('deeplink_type'), w = g('when');
        if (!single) { $('[data-c]', f).hidden = a !== 'city'; $('[data-p]', f).hidden = !/place/.test(a); }
        $('[data-lp]', f).hidden = l !== 'place'; $('[data-lu]', f).hidden = l !== 'url'; $('[data-w]', f).hidden = w !== 'later'; $('.foot .btn', f).textContent = { now: 'إرسال الآن', later: 'جدولة', draft: 'حفظ المسودة' }[w];
        if (!single) { const v = val({ audience_type: a, av_city: g('av_city'), av_place: g('av_place') }), k = a + v; if (k !== last) { last = k; const n = await rpc('admin_push_reach', { p_type: a, p_value: v }).catch(() => null); if (last === k && n != null) $('[data-n]', f).textContent = n ? `يوصل ${n} جهاز` : 'ما فيه أجهزة مطابقة الحين'; } } };
      f.addEventListener('input', sync); sync(); },
    submit: async v => { mode = v.when; const lv = v.deeplink_type === 'place' ? v.dl_place : v.deeplink_type === 'url' ? v.dl_url.trim() : null;
      if (v.deeplink_type === 'url' && !/^https:\/\//.test(lv)) throw new Error('الرابط لازم يبدأ بـ https://'); if (mode === 'later' && !(new Date(v.at) > new Date())) throw new Error('اختر وقتًا قادمًا');
      const w = { title_ar: v.title_ar.trim(), body_ar: v.body_ar.trim(), audience_type: single ? 'user' : v.audience_type, audience_value: val(v), deeplink_type: v.deeplink_type, deeplink_value: lv, scheduled_at: mode === 'later' ? new Date(v.at).toISOString() : null, status: mode === 'later' ? 'scheduled' : 'draft' };
      if (edit || id) { id ||= c.id; await upd('notification_campaigns', id, w); } else id = (await q(sb.from('notification_campaigns').insert({ ...w, created_by: S.me.id }).select('id').single())).id;
      if (mode === 'now') { const o = await fire({ campaign_id: id }); setTimeout(() => told(o), 50); } } });
  if (r && mode !== 'now') toast(mode === 'later' ? 'انجدول الإشعار' : 'انحفظت المسودة');
  if (id) cur[0] === 'notif' ? again() : single || go('notif');
};

/* ───────── الإعلانات ───────── */
VIEW.ads = async () => {
  const [B, K] = await Promise.all([q(sb.from('banners').select('*,places(name_ar)').order('sort_order')), keys('ads')]); S.bans = B; const now = Date.now();
  const st = b => !b.is_active ? ['متوقف', ''] : b.starts_at && new Date(b.starts_at) > now ? ['يبدأ ' + date(b.starts_at), 'a'] : b.ends_at && new Date(b.ends_at) < now ? ['انتهى', 'r'] : ['ظاهر الآن', 'g'];
  return head('الإعلانات', add('newBanner', 'إعلان')) + (B.length ? `<div class="charts">${B.map((b, i) => { const s = st(b); return `<div class="stack" style="gap:10px;align-content:start"><img class="ban" src="${esc(b.image_url)}" alt="${esc(b.title_ar || '')}" loading="lazy">
    <div class="row wrap"><b class="sp">${esc(b.title_ar || 'بدون عنوان')}</b><span class="tag ${s[1]}">${s[0]}</span></div><span class="muted">${b.impressions} ظهور · ${b.clicks} نقرة${b.ends_at ? ' · ينتهي ' + date(b.ends_at) : ''}${b.places ? ' · يفتح ' + esc(b.places.name_ar) : ''}</span>
    <div class="acts" style="margin:0"><button class="btn ${b.is_active ? 'line' : ''} sm" data-act="bt" data-id="${b.id}">${b.is_active ? 'إيقاف' : 'تشغيل'}</button><button class="btn line sm" data-act="newBanner" data-id="${b.id}">تعديل</button>
    ${i ? `<button class="icb" data-act="bup" data-id="${b.id}" aria-label="قدّمه">${ic('arrow-up')}</button>` : ''}<button class="icb red" data-act="bd" data-id="${b.id}" aria-label="حذف">${ic('trash')}</button></div></div>`; }).join('')}</div>` : empty('ما فيه إعلانات بعد')) +
    `<section class="sec"><h2>المساحات الشاغرة</h2><p class="muted">تظهر بعد إعلاناتك في الشريط وتفتح الواتساب لمن يبي يعلن.</p>${K.map(keyRow).join('')}</section>`;
};
ACT.bt = async d => { const b = S.bans.find(x => x.id === d.id); await upd('banners', b.id, { is_active: !b.is_active }); again(); };
ACT.bup = async d => { const L = S.bans, i = L.findIndex(x => x.id === d.id);[L[i - 1], L[i]] = [L[i], L[i - 1]]; for (let k = 0; k < L.length; k++) if (L[k].sort_order !== k + 1) await upd('banners', L[k].id, { sort_order: k + 1 }); again(); };
ACT.bd = async d => { if (await ask('حذف الإعلان؟', 'ينحذف مع إحصائياته نهائيًا. الإيقاف يخفيه بدون حذف.', 'حذف', 1)) { await del('banners', d.id); again(); } };
ACT.newBanner = async d => {
  const b = d.id ? S.bans.find(x => x.id === d.id) : { link_type: 'none', is_active: true }; let img = b.image_url;
  const P = await q(sb.from('places').select('id,name_ar').eq('status', 'published').order('name_ar')), im = () => img ? `<img class="ban" src="${esc(img)}" alt="">` : `<span class="up">${ic('image-square')}اختر صورة الإعلان<span class="muted">1050 × 396 بكسل، وأي مقاس ثاني ينقص من الوسط</span></span>`;
  if (await form({ title: d.id ? 'تعديل الإعلان' : 'إعلان جديد', body: `<button type="button" data-pic aria-label="صورة الإعلان">${im()}</button>${fld('العنوان', 'title_ar', b.title_ar)}<div class="two">${sel('عند الضغط يفتح', 'link_type', [['none', 'لا شيء'], ['place', 'صفحة مكان'], ['url', 'رابط']], b.link_type)}
    <div data-lp>${sel('المكان', 'place', P.map(p => [p.id, p.name_ar]), b.place_id)}</div><div data-lu>${fld('الرابط', 'url', b.link_type === 'url' ? b.link_value : '', 'type="url" dir="ltr" placeholder="https://"')}</div>
    ${fld('يبدأ (اختياري)', 'starts_at', b.starts_at ? local(b.starts_at) : '', 'type="datetime-local"')}${fld('ينتهي (اختياري)', 'ends_at', b.ends_at ? local(b.ends_at) : '', 'type="datetime-local"')}</div>${sw('ظاهر في التطبيق', 'is_active', b.is_active)}`,
    on: f => { const s = () => { const l = f.elements.link_type.value; $('[data-lp]', f).hidden = l !== 'place'; $('[data-lu]', f).hidden = l !== 'url'; }; f.addEventListener('change', s); s();
      $('[data-pic]', f).onclick = async () => { try { const u = await upload({ bucket: 'banners', folder: 'ads', w: 1050, h: 396, crop: 1 }); if (u) { img = u; $('[data-pic]', f).innerHTML = im(); } } catch (e) { toast(ar(e), 1); } }; },
    submit: async v => { if (!img) throw new Error('اختر صورة الإعلان'); if (v.link_type === 'url' && !/^https:\/\//.test(v.url)) throw new Error('الرابط لازم يبدأ بـ https://'); if (v.starts_at && v.ends_at && v.ends_at <= v.starts_at) throw new Error('وقت النهاية لازم يكون بعد البداية');
      const t = x => x ? new Date(x).toISOString() : null, w = { image_url: img, image_width: 1050, image_height: 396, title_ar: v.title_ar.trim() || null, link_type: v.link_type, place_id: v.link_type === 'place' ? v.place : null, link_value: v.link_type === 'place' ? v.place : v.link_type === 'url' ? v.url : null, starts_at: t(v.starts_at), ends_at: t(v.ends_at), is_active: v.is_active };
      if (d.id) await upd('banners', d.id, w); else { const m = await q(sb.from('banners').select('sort_order').order('sort_order', { ascending: false }).limit(1)); await q(sb.from('banners').insert({ ...w, sort_order: (m[0]?.sort_order || 0) + 1, created_by: S.me.id })); } } })) { toast('انحفظ الإعلان'); cur[0] === 'ads' ? again() : go('ads'); }
};

/* ───────── المستخدمون ───────── */
VIEW.users = async () => { const s = (await rpc('admin_user_stats'))[0]; S.users = await rpc('admin_list_users', { p_search: null });
  return head('المستخدمون') + `<div class="nums" style="margin-bottom:22px">${[[s.total, 'مسجّل'], [s.celiac, 'سيلياك'], [s.new_7d, 'جديد هذا الأسبوع'], [s.banned, 'محظور']].map(x => `<div><div class="big">${x[0]}</div><span class="muted">${x[1]}</span></div>`).join('')}</div>
  <div class="stack"><label class="search">${ic('magnifying-glass')}<input type="search" placeholder="ابحث بالاسم أو البريد" aria-label="بحث" data-input="uq"></label>${chips([['all', 'الكل'], ['staff', 'الفريق'], ['celiac', 'سيلياك'], ['banned', 'محظور']], state.f || 'all', 'uf')}</div><div id="ul" style="margin-top:14px"></div>`; };
AFTER.users = () => { const f = state.f || 'all', s = norm(state.q), L = S.users.filter(u => (f === 'all' || (f === 'staff' ? u.role !== 'user' : f === 'celiac' ? u.is_celiac : u.is_banned)) && (!s || norm(u.full_name + ' ' + u.email).includes(s)));
  $('#ul').innerHTML = L.length ? `<div class="list">${L.slice(0, 300).map(u => `<a class="li" href="#/user/${u.id}"><span class="logo r">${ic('user-circle')}</span><span class="t"><b>${esc(u.full_name || 'مستخدم')}</b><span class="muted" dir="ltr">${esc(u.email)}</span></span>
    ${u.is_banned ? '<span class="tag r">محظور</span>' : u.role !== 'user' ? `<span class="tag g">${ROLE[u.role]}</span>` : ''}</a>`).join('')}</div>` : empty('ما فيه نتائج'); };
ACT.uq = (d, e) => { state.q = e.value; AFTER.users(); };
ACT.uf = (d, b) => { state.f = d.v; $$('.chip', b.parentNode).forEach(c => c.setAttribute('aria-pressed', c === b)); AFTER.users(); };
VIEW.user = async id => {
  const [L, P, V] = await Promise.all([S.users && !state.fresh ? S.users : rpc('admin_list_users', { p_search: null }), q(sb.from('profiles').select('*').eq('id', id).single()), q(sb.from('votes').select(VCOL).eq('user_id', id).order('created_at', { ascending: false }).limit(50))]);
  S.users = L; const u = S.u = { ...L.find(x => x.id === id), ...P }, me = id === S.me.id;
  return head(esc(u.full_name), '', 'users') + `<div class="row" style="gap:18px">${pic(u.avatar_url, 'lg r', 'user-circle')}<div class="stack" style="gap:6px;justify-items:start"><span dir="ltr" style="overflow-wrap:anywhere">${esc(u.email)}</span><div class="row wrap"><span class="tag ${u.role !== 'user' ? 'g' : ''}">${ROLE[u.role]}</span>${u.is_celiac ? '<span class="tag g">سيلياك</span>' : ''}${u.is_banned ? '<span class="tag r">محظور</span>' : ''}</div>
    <span class="muted">سجّل ${date(u.created_at)} · آخر دخول ${date(u.last_sign_in_at)}</span></div></div>
  ${S.admin ? `<div class="acts sec"><button class="btn soft" data-act="ue">${ic('pencil-simple')}تعديل البيانات</button><button class="btn soft" data-act="newPush" data-user="${u.id}" data-name="${esc(u.full_name)}">${ic('bell')}أرسل له إشعار</button>
    ${me ? '' : `<button class="btn line" data-act="ur">تغيير الدور</button><button class="btn line" data-act="ub">${ic('prohibit')}${u.is_banned ? 'رفع الحظر' : 'حظر'}</button><button class="btn red" data-act="ud">${ic('trash')}حذف الحساب</button>`}</div>` : ''}
  <section class="sec"><h2 style="margin-bottom:12px">تجاربه (${u.votes_count ?? V.length})</h2>${V.length ? `<div class="list">${V.map(v => vote(v)).join('')}</div>` : empty('ما كتب أي تجربة')}</section>`;
};
const fresh = t => { state.fresh = 1; toast(t); again(); };
ACT.ue = async () => { const u = S.u, c = await cityOpts(u.city); if (await form({ title: 'بيانات المستخدم', body: fld('الاسم', 'n', u.full_name, 'required') + sel('المدينة', 'c', [['', 'غير محددة'], ...c], u.city) + sw('مصاب بالسيلياك', 'ce', u.is_celiac), submit: v => rpc('admin_edit_user', { p_user: u.id, p_name: v.n, p_city: v.c, p_celiac: v.ce }) })) fresh('انحفظت البيانات'); };
ACT.ur = async () => { if (await form({ title: 'دور المستخدم', body: `<p class="muted">المدير يتحكم بكل شي. المشرف يراجع الأماكن والتجارب والبلاغات فقط.</p>${sel('الدور', 'r', Object.entries(ROLE), S.u.role)}`, submit: v => rpc('admin_set_role', { p_email: S.u.email, p_role: v.r }) })) fresh('تغيّر الدور'); };
ACT.ub = async () => { const b = !S.u.is_banned; if (!b || await ask('حظر المستخدم؟', 'ما يقدر يقيّم ولا يضيف أماكن، وتبقى تجاربه السابقة.', 'حظر', 1)) { await rpc('admin_set_ban', { p_user: S.u.id, p_banned: b }); fresh(b ? 'انحظر' : 'ارتفع الحظر'); } };
ACT.ud = async () => { if (await form({ title: 'حذف الحساب نهائيًا', ok: 'حذف نهائي', red: 1, body: `<p>ينحذف حسابه وكل تجاربه، وما فيه رجعة. الأماكن اللي أضافها تبقى.</p>${fld('اكتب بريده للتأكيد', 'e', '', 'dir="ltr" autocomplete="off"')}`,
  submit: v => { if (v.e.trim().toLowerCase() !== S.u.email.toLowerCase()) throw new Error('البريد غير مطابق'); return rpc('admin_delete_user', { p_user: S.u.id }); } })) { S.users = null; toast('انحذف الحساب'); go('users'); } };

/* ───────── واجهة التطبيق ───────── */
const GR = [['home', 'نصوص الرئيسية'], ['sections', 'إظهار وإخفاء'], ['images', 'الصور'], ['cats', 'الأقسام'], ['safety', 'مستوى الأمان'], ['onboarding', 'شاشات البداية'], ['about', 'عن التطبيق'], ['legal', 'الخصوصية والشروط']];
async function keys(g) {
  const K = await q(sb.from('content_keys').select('*').eq('grp', g).order('sort').order('key')); if (!K.length) return K;
  const V = await q(sb.from('content_values').select('key,value,version,status').eq('locale', 'ar').in('key', K.map(k => k.key)).order('version'));
  S.k ||= {}; for (const k of K) { const m = V.filter(v => v.key === k.key); k.v = m.filter(v => v.status === 'published').pop()?.value ?? ''; k.max = m.pop()?.version || 0; S.k[k.key] = k; } return K;
}
const keyRow = k => k.kind === 'toggle' ? `<div class="key">${sw(esc(k.description), k.key, k.v === '1', `data-change="ktog" data-k="${esc(k.key)}"`)}</div>`
  : `<div class="key"><div class="row"><label for="k-${esc(k.key)}" class="sp muted">${esc(k.description || k.key)}</label>${k.is_safety_critical ? '<span class="tag a">نص صحي</span>' : ''}<button class="icb" data-act="khist" data-k="${esc(k.key)}" aria-label="النسخ السابقة">${ic('clock-counter-clockwise')}</button></div>
  ${k.kind === 'long' ? `<textarea id="k-${esc(k.key)}" data-input="kin" data-k="${esc(k.key)}" ${k.v.length > 400 ? 'style="min-height:320px"' : ''}>${esc(k.v)}</textarea>` : `<input id="k-${esc(k.key)}" data-input="kin" data-k="${esc(k.key)}" value="${esc(k.v)}" ${/email|whatsapp|ios_id/.test(k.key) ? 'dir="ltr"' : ''}>`}<div hidden><button class="btn sm" data-act="ksave" data-k="${esc(k.key)}">نشر في التطبيق</button></div></div>`;
const put = async (key, value, note) => { const k = S.k[key]; await q(sb.from('content_values').insert({ key, locale: 'ar', value, version: k.max + 1, status: 'published', change_note: note || null, updated_by: S.me.id })); k.max++; k.v = value; };
ACT.kin = (d, e) => { e.parentNode.lastElementChild.hidden = e.value.trim() === S.k[d.k].v; };
ACT.ksave = async d => { const e = $(`#k-${CSS.escape(d.k)}`), k = S.k[d.k], v = e.value.trim(); if (!v && k.key !== 'app.ios_id' && k.key !== 'contact.whatsapp') throw new Error('اكتب النص أولًا');
  if (k.key === 'contact.whatsapp' && v && !/^\d{10,15}$/.test(v)) throw new Error('الرقم بالصيغة الدولية وأرقام فقط، مثل 9665xxxxxxxx');
  let n; if (k.is_safety_critical) { const r = await form({ title: 'سبب التغيير', ok: 'نشر', body: `<p class="muted">هذا نص صحي يعتمد عليه المرضى، ويتسجل سبب تغييره.</p>${area('السبب', 'n', '', 'required')}` }); if (!r?.n.trim()) return; n = r.n.trim(); }
  await put(d.k, v, n); e.parentNode.lastElementChild.hidden = true; toast('انتشر في التطبيق'); };
ACT.ktog = async (d, e) => { await put(d.k, e.checked ? '1' : '0'); toast(e.checked ? 'تفعّل' : 'توقّف'); };
ACT.khist = async d => { const L = await q(sb.from('content_values').select('*,profiles(full_name)').eq('key', d.k).eq('locale', 'ar').order('version', { ascending: false }).limit(20)); let b;
  await form({ title: 'النسخ السابقة', no: 'إغلاق', ok: 'تم', on: f => $$('[data-r]', f).forEach(x => x.onclick = () => { b = L[x.dataset.r].value; $('#dlg').close(); }), body: L.length ? `<div class="list">${L.map((v, i) => `<div class="li"><div class="t"><span class="muted">${date(v.updated_at, 1)}${v.profiles ? ' · ' + esc(v.profiles.full_name) : ''}</span><div class="q">${esc(v.value.slice(0, 220))}${v.value.length > 220 ? '…' : ''}</div></div>${i ? `<button type="button" class="btn line sm" data-r="${i}">استرجاع</button>` : ''}</div>`).join('')}</div>` : '<p>ما فيه نسخ سابقة</p>' });
  if (b != null) { const e = $(`#k-${CSS.escape(d.k)}`); e.value = b; ACT.kin(d, e); toast('اضغط «نشر في التطبيق» لاعتماده'); } };
VIEW.look = async g => { g = GR.some(x => x[0] === g) ? g : 'home'; const K = await keys(g);
  const H = { legal: 'هذه نسخة التطبيق. صفحات الموقع glutpass.com لها نسختها المستقلة.', images: 'أي صورة ترفعها تحل محل المدمجة في التطبيق.', sections: 'اللي توقفه يختفي من الشاشة الرئيسية.', about: 'البريد والواتساب يستخدمهم زر «تواصل معنا» وزر الإعلانات.' }[g] || '';
  return head('واجهة التطبيق') + chips(GR, g, 'lg') + `<p class="muted" style="margin:14px 0">${H ? H + ' ' : ''}يوصل التغيير للمستخدم عند فتح التطبيق من جديد.</p>` + (g === 'images' ? `<div class="grid">${K.map(k => { const n = k.key.slice(4), i = n.startsWith('c_');
    return `<div class="pic ${i ? 'icon' : ''}"><img src="${esc(k.v || `img/${n}.webp`)}" alt="" loading="lazy"><b>${esc(k.description)}</b><div class="row wrap"><button class="btn soft sm" data-act="kimg" data-k="${esc(k.key)}">تغيير</button>${k.v ? `<button class="btn line sm" data-act="kreset" data-k="${esc(k.key)}">الأصلية</button>` : ''}</div></div>`; }).join('')}</div>` : K.map(keyRow).join('')); };
ACT.lg = d => go('look/' + d.v);
ACT.kimg = async d => { const u = await upload({ bucket: 'banners', folder: 'app', w: 1400, h: 1800 }); if (u) { await put(d.k, u); toast('تغيّرت الصورة'); again(); } };
ACT.kreset = async d => { await put(d.k, ''); toast('رجعت الصورة الأصلية'); again(); };

/* ───────── النصيحة والمدن والكلمات ───────── */
VIEW.tips = async () => { const T = S.tips = await q(sb.from('community_tips').select('*').order('sort_order')); const live = T.find(t => t.is_active);
  return head('نصيحة المجتمع', add('tip', 'نصيحة')) + `<p class="muted" style="margin-bottom:14px">تظهر في شاشة البحث أول نصيحة مفعّلة.</p>` + (T.length ? `<div class="list">${T.map(t => `<div class="li ${t.is_active ? '' : 'off'}"><div class="t"><b>${esc(t.title_ar)}</b><div>${esc(t.body_ar)}</div>${t === live ? '<span class="tag g" style="margin-top:6px">ظاهرة الآن</span>' : ''}<div class="acts"><button class="btn line sm" data-act="tip" data-id="${t.id}">تعديل</button><button class="btn red sm" data-act="tdel" data-id="${t.id}">حذف</button></div></div></div>`).join('')}</div>` : empty('ما فيه نصائح')); };
ACT.tip = async d => { const t = d.id ? S.tips.find(x => x.id === d.id) : { title_ar: 'نصيحة المجتمع', is_active: true, sort_order: S.tips.length + 1 };
  if (await form({ title: d.id ? 'تعديل النصيحة' : 'نصيحة جديدة', body: fld('العنوان', 'title_ar', t.title_ar, 'required') + area('النص', 'body_ar', t.body_ar, 'required') + fld('الترتيب', 'sort_order', t.sort_order, 'type="number"') + sw('مفعّلة', 'is_active', t.is_active),
    submit: v => { const w = { title_ar: v.title_ar.trim(), body_ar: v.body_ar.trim(), sort_order: +v.sort_order || 0, is_active: v.is_active }; return d.id ? upd('community_tips', d.id, w) : q(sb.from('community_tips').insert(w)); } })) { toast('انحفظت'); again(); } };
ACT.tdel = async d => { if (await ask('حذف النصيحة؟', 'تنحذف نهائيًا.', 'حذف', 1)) { await del('community_tips', d.id); again(); } };
VIEW.cities = async () => { const [C, P] = await Promise.all([q(sb.from('cities').select('*').order('sort_order').order('name_ar')), q(sb.from('places').select('city').eq('status', 'published'))]); S.cities = C;
  return head('المدن', add('city', 'مدينة')) + `<p class="muted" style="margin-bottom:14px">بنفس ترتيبها في اختيار المدينة داخل التطبيق.</p><div class="list">${C.map((c, i) => `<div class="li ${c.is_active ? '' : 'off'}"><div class="t"><b>${esc(c.name_ar)}</b><span class="muted">${P.filter(p => norm(p.city) === norm(c.name_ar)).length} مكان${c.is_active ? '' : ' · مخفية'}</span></div>
    ${i ? `<button class="icb" data-act="cup" data-i="${i}" aria-label="ارفع ${esc(c.name_ar)}">${ic('arrow-up')}</button>` : ''}<button class="icb" data-act="cvis" data-id="${c.id}" aria-label="${c.is_active ? 'إخفاء' : 'إظهار'}">${ic(c.is_active ? 'eye' : 'eye-slash')}</button><button class="icb" data-act="city" data-id="${c.id}" aria-label="تعديل">${ic('pencil-simple')}</button><button class="icb red" data-act="cdel" data-id="${c.id}" aria-label="حذف">${ic('trash')}</button></div>`).join('')}</div>`; };
ACT.city = async d => { const c = S.cities.find(x => x.id === d.id); if (await form({ title: c ? 'تعديل المدينة' : 'مدينة جديدة', body: fld('الاسم', 'n', c?.name_ar, 'required') + (c ? '<p class="muted">أماكن هذه المدينة يتغيّر اسم مدينتها معها.</p>' : ''), submit: async v => { const n = v.n.trim(); if (n.length < 2) throw new Error('اكتب اسم المدينة');
  if (!c) return q(sb.from('cities').insert({ name_ar: n, sort_order: S.cities.length + 1, created_by: S.me.id })); await upd('cities', c.id, { name_ar: n }); await q(sb.from('places').update({ city: n }).eq('city', c.name_ar)); } })) { toast('انحفظت'); again(); } };
ACT.cvis = async d => { const c = S.cities.find(x => x.id === d.id); await upd('cities', c.id, { is_active: !c.is_active }); again(); };
ACT.cup = async d => { const L = S.cities, i = +d.i;[L[i - 1], L[i]] = [L[i], L[i - 1]]; for (let k = 0; k < L.length; k++) if (L[k].sort_order !== k + 1) await upd('cities', L[k].id, { sort_order: k + 1 }); again(); };
ACT.cdel = async d => { if (await ask('حذف المدينة؟', 'أماكنها تبقى كما هي. الإخفاء يكفي غالبًا.', 'حذف', 1)) { await del('cities', d.id); again(); } };
VIEW.words = async () => { const W = await q(sb.from('banned_words').select('*').order('created_at', { ascending: false })); S.words = W;
  return head('الكلمات المحظورة', add('word', 'كلمة')) + `<p class="muted" style="margin-bottom:14px">أي إضافة أو تعليق فيه كلمة منها ما ينتشر، ويوصلك في المراجعة.</p>` + (W.length ? `<div class="list">${W.map(w => `<div class="li"><div class="t">${sw(esc(w.word), 'w', w.is_active, `data-change="wt" data-id="${w.id}"`)}</div><button class="icb red" data-act="wd" data-id="${w.id}" aria-label="حذف ${esc(w.word)}">${ic('trash')}</button></div>`).join('')}</div>` : empty('ما فيه كلمات محظورة')); };
ACT.word = async () => { if (await form({ title: 'كلمة محظورة', ok: 'إضافة', body: fld('الكلمة', 'w', '', 'required'), submit: v => q(sb.from('banned_words').insert({ word: v.w.trim() })) })) again(); };
ACT.wt = (d, e) => upd('banned_words', d.id, { is_active: e.checked });
ACT.wd = async d => { if (await ask('حذف الكلمة؟', 'تصير مسموحة في التطبيق.', 'حذف', 1)) { await del('banned_words', d.id); again(); } };

/* ───────── السجل والإعدادات ───────── */
const audit = a => `<div class="li"><div class="t">${a.places ? `<a href="#/place/${a.place_id}"><b>${esc(a.places.name_ar)}</b></a>` : ''}<div class="row wrap">${a.old_status ? safeTag(a.old_status) : '<span class="tag">من التجارب</span>'}${ic('caret-left')}${a.new_status ? safeTag(a.new_status) : '<span class="tag">من التجارب</span>'}</div>${a.reason ? `<div class="q">${esc(a.reason)}</div>` : ''}<span class="muted">${esc(a.profiles?.full_name || 'النظام')} · ${date(a.created_at, 1)}</span></div></div>`;
VIEW.log = async () => { const f = state.f || 'safety'; const h = head('سجل التغييرات') + chips([['safety', 'مستوى الأمان'], ['content', 'النصوص والإعدادات']], f, 'logf') + '<div style="margin-top:14px">';
  if (f === 'safety') { const L = await q(sb.from('safety_audit_log').select('*,places(name_ar),profiles(full_name)').order('created_at', { ascending: false }).limit(100)); return h + (L.length ? `<div class="list">${L.map(audit).join('')}</div>` : empty('ما فيه تغييرات')) + '</div>'; }
  const L = await q(sb.from('content_values').select('*,content_keys(description,kind),profiles(full_name)').not('updated_by', 'is', null).order('updated_at', { ascending: false }).limit(100));
  return h + (L.length ? `<div class="list">${L.map(v => `<div class="li"><div class="t"><b>${esc(v.content_keys?.description || v.key)}</b><div class="q">${v.content_keys?.kind === 'toggle' ? (v.value === '1' ? 'تفعّل' : 'توقّف') : esc(v.value.slice(0, 160))}</div>${v.change_note ? `<div class="muted">السبب: ${esc(v.change_note)}</div>` : ''}<span class="muted">${esc(v.profiles?.full_name)} · ${date(v.updated_at, 1)}</span></div></div>`).join('')}</div>` : empty('ما فيه تغييرات')) + '</div>'; };
ACT.logf = d => { state.f = d.v; again(); };
VIEW.settings = async () => { const K = S.admin ? await keys('submit') : [];
  return head('الإعدادات') + (K.length ? `<h2>إضافات المستخدمين</h2>${K.map(keyRow).join('')}` : '') + `<section class="sec"><h2 style="margin-bottom:12px">حسابي</h2><p>${esc(S.me.full_name)}، ${ROLE[S.me.role]}</p><p class="muted" dir="ltr" style="text-align:right">${esc(S.email)}</p>
  <div class="acts"><button class="btn soft" data-act="myname">تغيير الاسم</button><button class="btn soft" data-act="mypw">تغيير كلمة المرور</button><button class="btn line" data-act="out">${ic('sign-out')}تسجيل الخروج</button></div></section>`; };
ACT.myname = async () => { let n; if (await form({ title: 'اسمي', body: fld('الاسم', 'n', S.me.full_name, 'required'), submit: v => { n = v.n.trim(); return upd('profiles', S.me.id, { full_name: n }); } })) { S.me.full_name = n; again(); } };
ACT.mypw = async () => { if (await form({ title: 'كلمة مرور جديدة', body: fld('كلمة المرور', 'p', '', 'type="password" minlength="8" required autocomplete="new-password" dir="ltr"'), submit: async v => { const { error } = await sb.auth.updateUser({ password: v.p }); if (error) throw /different/.test(error.message) ? new Error('اختر كلمة غير الحالية') : error; } })) toast('تغيّرت كلمة المرور'); };

/* ───────── الدخول ───────── */
function login(msg) {
  $('#root').innerHTML = `<div class="login"><div class="ph">${leaf}</div><form id="lf"><h1>${mark()}لوحة التحكم</h1><p class="muted">الدخول لفريق GlutPass فقط</p>
    <label class="f"><span>البريد</span><input name="e" type="email" dir="ltr" autocomplete="username" required></label><label class="f"><span>كلمة المرور</span><input name="p" type="password" dir="ltr" autocomplete="current-password" required></label>
    <button class="btn">دخول</button><button class="btn line" type="button" id="fp">نسيت كلمة المرور</button></form></div>`;
  if (msg) toast(msg, 1); const f = $('#lf');
  f.onsubmit = async e => { e.preventDefault(); const b = $('.btn', f); b.disabled = true; const { error } = await sb.auth.signInWithPassword({ email: f.e.value.trim(), password: f.p.value }); b.disabled = false; if (error) toast(ar(error), 1); else boot(); };
  $('#fp').onclick = async () => { if (!f.e.value.trim()) return toast('اكتب بريدك أولًا', 1); const { error } = await sb.auth.resetPasswordForEmail(f.e.value.trim(), { redirectTo: 'https://glutpass.com/reset' }); toast(error ? ar(error) : 'أرسلنا رابط التغيير على بريدك', !!error); };
}
async function boot() {
  $('#root').innerHTML = loader;
  const { data } = await sb.auth.getSession(); if (!data.session) return login();
  try {
    const me = await q(sb.from('profiles').select('*').eq('id', data.session.user.id).single());
    if (!['admin', 'moderator'].includes(me.role) || me.is_banned) { await sb.auth.signOut(); return login('حسابك ما عنده صلاحية دخول اللوحة'); }
    S.me = me; S.email = data.session.user.email; S.admin = me.role === 'admin'; shell(); await render(); if (cur[0] !== 'home') { await badges(); marks(); }
  } catch (e) { $('#root').innerHTML = empty(esc(ar(e)), '<button class="btn soft" data-act="hard">إعادة المحاولة</button>'); }
}
boot();
