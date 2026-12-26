import { sb } from './client.js';
import './auth.js';

// شعار التطبيق بدل الحرف — في شاشة الدخول والشريط الجانبي وأيقونة التبويب
(() => {
  const url = './icon.svg';
  document.querySelectorAll('.logo').forEach(el => {
    el.textContent = '';
    el.style.background = `url(${url}) center/cover no-repeat`;
  });
  const l = document.createElement('link');
  l.rel = 'icon'; l.type = 'image/svg+xml'; l.href = url;
  document.head.append(l);
})();
const $ = s => document.querySelector(s);
const esc = s => String(s??'').replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

const TABS = [['home','نظرة عامة'],['content','نصوص التطبيق'],['banners','البنرات'],
  ['subs','المساهمات'],['places','الأماكن والأمان'],
  ['mod','البلاغات والمستخدمون'],['notif','الإشعارات']];
let tab='home';

async function boot(){
  const { data:{ user } } = await sb.auth.getUser();
  if (!user) return;
  const { data:p } = await sb.from('profiles').select('full_name,role').eq('id',user.id).maybeSingle();
  if (!p || (p.role!=='admin' && p.role!=='moderator')) {
    $('#lerr').textContent='هذا الحساب ليس مشرفاً.'; await sb.auth.signOut(); return; }
  $('#login').hidden=true; $('#app').hidden=false;
  $('#who').textContent=(p.full_name||'مشرف')+' · '+(p.role==='admin'?'مدير النظام':'مشرف');
  $('#nav').innerHTML=TABS.map(t=>`<button data-t="${t[0]}" class="${t[0]===tab?'on':''}">${t[1]}</button>`).join('');
  $('#nav').onclick = e => { const b=e.target.closest('button'); if(!b) return;
    tab=b.dataset.t; [...$('#nav').children].forEach(x=>x.classList.toggle('on',x.dataset.t===tab)); render(); };
  render();
}
function render(){
  $('#ttl').textContent=TABS.find(t=>t[0]===tab)[1];
  $('#view').innerHTML='<p class="muted">جارِ التحميل…</p>';
  ({home:vHome,content:vContent,banners:vBanners,subs:vSubs,
    places:vPlaces,mod:vMod,notif:vNotif})[tab]();
}

async function vHome(){
  const [pl,sub,rep] = await Promise.all([
    sb.from('places').select('id,name_ar,city,effective_safety_status,override_safety_status,safety_votes_count,dishes_count'),
    sb.from('place_submissions').select('id').eq('status','pending'),
    sb.from('reports').select('id').eq('status','open')]);
  const P=pl.data||[], tot=P.length||1;
  const cnt=s=>P.filter(x=>x.effective_safety_status===s).length;
  const dishes=P.reduce((a,x)=>a+(x.dishes_count||0),0);
  const exp=P.reduce((a,x)=>a+(x.safety_votes_count||0),0);
  const ov=P.filter(x=>x.override_safety_status);
  const K=[['أماكن منشورة',P.length,'var(--green)','var(--greenLt)'],
    ['مساهمات تنتظر',(sub.data||[]).length,'var(--amber)','var(--amberLt)'],
    ['تجارب أمان',exp,'var(--green)','var(--greenLt)'],
    ['بلاغات مفتوحة',(rep.data||[]).length,'var(--red)','var(--redLt)']];
  const D=[['آمن للسيلياك',cnt('SEPARATE_PREP'),'var(--green)'],
    ['تحقّق قبل الطلب',cnt('SHARED_PREP'),'var(--amber)'],
    ['غير معروف',cnt('UNKNOWN'),'var(--grey)']];
  $('#view').innerHTML=`
  <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:14px;margin-bottom:20px">
    ${K.map(k=>`<div class="card" style="padding:16px">
      <div style="width:32px;height:32px;border-radius:10px;background:${k[3]};margin-bottom:10px"></div>
      <b style="font-size:26px;color:${k[2]};display:block">${k[1]}</b>
      <span class="muted">${k[0]}</span></div>`).join('')}</div>
  <div class="grid">
    <div class="card"><b>تجاوزات يدوية سارية</b>
      <p class="muted" style="margin:4px 0 14px">تصنيفات أوقفها مشرف عن الحساب التلقائي</p>
      ${ov.length?ov.map(x=>`<div class="row" style="padding:10px 0;border-top:1px solid var(--border)">
        <span class="pill" style="color:var(--amber);background:var(--amberLt)">مقفل</span>
        <div style="flex:1"><b style="font-size:13px">${esc(x.name_ar)}</b>
        <div class="muted">${esc(x.city)}</div></div></div>`).join('')
        :'<p class="muted">لا توجد تجاوزات — كل التصنيفات محسوبة تلقائياً ✓</p>'}</div>
    <div class="card"><b>توزيع تصنيف الأمان</b>
      <p class="muted" style="margin:4px 0 16px">${P.length} مكاناً · ${dishes} طبقاً</p>
      ${D.map(d=>`<div style="margin-bottom:16px">
        <div class="row" style="margin-bottom:6px"><span style="font-size:12.5px">${d[0]}</span>
        <div class="sp"></div><b style="color:${d[2]};font-size:12.5px">${d[1]} مكان</b></div>
        <div style="height:9px;background:var(--bg);border-radius:5px;overflow:hidden">
        <div style="height:100%;width:${Math.round(d[1]/tot*100)}%;background:${d[2]};
          border-radius:5px;margin-right:auto"></div></div></div>`).join('')}</div>
  </div>`;
}
  let curKey=null;
async function vContent(){
  const { data:keys } = await sb.from('content_keys')
    .select('key,screen,description,tier,is_safety_critical').order('tier').order('key');
  const { data:vals } = await sb.from('content_values')
    .select('key,value,version,status').eq('status','published');
  const cur={}; for(const v of (vals||[])) cur[v.key]=v;
  const TC={A:['أ','var(--green)','var(--greenLt)'],B:['ب','var(--red)','var(--redLt)'],
    C:['ج','var(--blue)','var(--blueLt)']};
  $('#view').innerHTML=`<div class="grid">
    <div class="card"><table><thead><tr><th>المفتاح</th><th>الشاشة</th>
    <th>النص المنشور</th><th>الطبقة</th></tr></thead><tbody>
    ${(keys||[]).map(k=>{const t=TC[k.tier];return `<tr data-k="${esc(k.key)}" style="cursor:pointer"
      class="${k.key===curKey?'sel':''}">
      <td><b style="font-size:12px">${esc(k.key)}</b></td>
      <td class="muted">${esc(k.screen)}</td>
      <td>${esc(cur[k.key]?.value||'—')}</td>
      <td><span class="pill" style="color:${t[1]};background:${t[2]}">${t[0]}</span>
      ${k.is_safety_critical?'<span class="pill" style="color:var(--red)">حرج</span>':''}</td></tr>`;}).join('')}
    </tbody></table></div>
    <div id="ed" class="card"><p class="muted">اختر مفتاحاً من الجدول لتحريره</p></div></div>`;
  $('#view').querySelector('tbody').onclick = e => {
    const tr=e.target.closest('tr'); if(!tr) return;
    curKey=tr.dataset.k;
    [...tr.parentNode.children].forEach(x=>x.classList.toggle('sel',x.dataset.k===curKey));
    editor(keys.find(k=>k.key===curKey),cur[curKey]);
    $('#ed').scrollIntoView({behavior:'smooth'});
  };
  if(curKey){const k=keys.find(x=>x.key===curKey); if(k) editor(k,cur[curKey]);}
}
function editor(k,v){
  const crit=k.is_safety_critical;
  $('#ed').innerHTML=`<b style="font-size:14px">${esc(k.key)}</b>
    <p class="muted" style="margin:4px 0 10px">${esc(k.description||'')}</p>
    ${crit?`<div class="warn">⚠ نص حرج للسلامة — تغييره يبدّل معنى تحذير صحي في التطبيق كله.
      يُسجَّل التعديل باسمك، والسبب إلزامي.</div>`:''}
    <label class="muted">النص المنشور حالياً</label>
    <div style="background:var(--bg);border:1px solid var(--border);border-radius:9px;
      padding:10px;margin:6px 0 14px;font-size:13px">${esc(v?.value||'— لا يوجد —')}</div>
    <label class="muted">النص الجديد</label>
    <textarea id="nv">${esc(v?.value||'')}</textarea>
    <label class="muted" style="display:block;margin-top:12px">سبب التغيير
      ${crit?'<span style="color:var(--red)">· إلزامي</span>':'(اختياري)'}</label>
    <input id="nn" placeholder="اشرح سبب التعديل...">
    <div class="row" style="margin-top:16px">
      <button class="btn" id="pub">نشر للتطبيق</button>
      <button class="btn sec" id="drf">حفظ كمسودة</button></div>
    <p id="cmsg" style="font-size:12px;margin-top:10px"></p>`;
  const msg=(t,c)=>{const e=$('#cmsg');e.textContent=t;e.style.color=c;};
  const save = async st => {
    const val=$('#nv').value.trim(), note=$('#nn').value.trim();
    if(!val) return msg('اكتب النص أولاً','var(--red)');
    if(crit && !note) return msg('السبب إلزامي للنصوص الحرجة','var(--red)');
    const { error } = await sb.from('content_values').insert({
      key:k.key, locale:'ar', value:val, version:(v?.version||0)+1,
      status:st, change_note:note||null,
      updated_by:(await sb.auth.getUser()).data.user.id });
    if(error) return msg(error.message,'var(--red)');
    msg(st==='published'?'✓ نُشر':'✓ حُفظ كمسودة','var(--green)');
    setTimeout(vContent,900);
  };
  $('#pub').onclick=()=>save('published');
  $('#drf').onclick=()=>save('draft');
}async function vBanners(){
  const { data:bs } = await sb.from('banners').select('*,places(name_ar)').order('sort_order');
  const { data:pl } = await sb.from('places').select('id,name_ar').order('name_ar');
  $('#view').innerHTML=`<div class="grid"><div>
    <div class="card" style="margin-bottom:20px"><b>البنرات في الشريط المتحرك</b>
    <p class="muted" style="margin:4px 0 14px">تتناوب أعلى الشاشة الرئيسية كل ٥ ثوانٍ</p>
    ${(bs||[]).length?(bs||[]).map((b,i)=>`<div class="row" style="padding:12px 0;
      border-top:${i?'1px solid var(--border)':'none'};flex-wrap:wrap">
      <img class="thumb" src="${esc(b.image_url)}" alt="">
      <div style="flex:1;min-width:120px"><b style="font-size:13px">${esc(b.title_ar||'بلا عنوان')}</b>
      <div class="muted">${esc(b.places?.name_ar||'—')} · ترتيب ${b.sort_order}</div>
      <div class="muted">${b.impressions} ظهور · ${b.clicks} نقرة</div></div>
      <button class="btn sec bt" data-id="${b.id}" data-a="${b.is_active}">${b.is_active?'إيقاف':'تفعيل'}</button>
      <button class="btn dgr bd" data-id="${b.id}">حذف</button></div>`).join('')
      :'<p class="muted">لا توجد بنرات بعد</p>'}</div>
    <div class="card"><b>رفع بنر جديد</b>
      <div class="drop" style="margin:14px 0" id="dz">اضغط لاختيار صورة الإعلان<br>
      <span style="font-weight:400;color:var(--grey)">PNG أو JPG · ١٠٥٠×٣٩٦ · حتى ٢ ميجابايت</span></div>
      <input type="file" id="fl" accept="image/*" hidden>
      <img id="pv" style="width:100%;border-radius:10px;display:none;margin-bottom:12px">
      <label class="muted">عنوان البنر</label><input id="bt" placeholder="تجربة أرمنية فاخرة وآمنة">
      <label class="muted" style="display:block;margin-top:10px">المطعم المرتبط</label>
      <select id="bp"><option value="">— بلا ربط —</option>
      ${(pl||[]).map(p=>`<option value="${p.id}">${esc(p.name_ar)}</option>`).join('')}</select>
      <label class="muted" style="display:block;margin-top:10px">الترتيب</label>
      <input id="bo" type="number" value="${(bs||[]).length+1}">
      <button class="btn" id="bup" style="width:100%;margin-top:14px">رفع ونشر</button>
      <p id="bmsg" style="font-size:12px;margin-top:10px"></p></div></div>
    <div class="card"><b>مواصفات ملف الإعلان</b>
      <p class="muted" style="margin:4px 0 12px">أرسلها للمطعم</p>
      <div class="spec"><b>١٠٥٠ × ٣٩٦ بكسل</b><span>النسبة ٢٫٦٥ : ١ · دقة @3x</span></div>
      <div class="sl"><span class="muted">الصيغة</span><b>PNG أو JPG</b></div>
      <div class="sl"><span class="muted">الحجم الأقصى</span><b>٢ ميجابايت</b></div>
      <div class="sl"><span class="muted">المنطقة الآمنة</span><b>٤٠ بكسل من كل جهة</b></div>
      <div class="sl"><span class="muted">أصغر خط</span><b>٢٤ بكسل</b></div>
      <div class="sl"><span class="muted">العرض في التطبيق</span><b>٣٥٠ × ١٣٢ نقطة</b></div></div></div>`;
  $('#dz').onclick=()=>$('#fl').click();
  $('#fl').onchange=e=>{const f=e.target.files[0]; if(!f) return;
    $('#pv').src=window.URL.createObjectURL(f); $('#pv').style.display='block';};
  const bm=(t,c)=>{const x=$('#bmsg');x.textContent=t;x.style.color=c;};
  $('#bup').onclick = async () => {
    const f=$('#fl').files[0];
    if(!f) return bm('اختر صورة أولاً','var(--red)');
    if(f.size>2097152) return bm('الحجم أكبر من ٢ ميجابايت','var(--red)');
    bm('جارِ الرفع…','var(--grey)');
    const name=Date.now()+'_'+f.name.replace(/[^\w.]/g,'_');
    const up=await sb.storage.from('banners').upload(name,f);
    if(up.error) return bm(up.error.message,'var(--red)');
    const url=sb.storage.from('banners').getPublicUrl(name).data.publicUrl;
    const { error } = await sb.from('banners').insert({
      title_ar:$('#bt').value.trim()||null, place_id:$('#bp').value||null,
      image_url:url, image_width:1050, image_height:396,
      link_type:$('#bp').value?'place':'none', link_value:$('#bp').value||null,
      sort_order:+$('#bo').value||1, is_active:true,
      created_by:(await sb.auth.getUser()).data.user.id });
    if(error) return bm(error.message,'var(--red)');
    bm('✓ رُفع ونُشر','var(--green)'); setTimeout(vBanners,800);
  };
  $('#view').onclick = async e => {
    const t=e.target.closest('.bt'), d=e.target.closest('.bd');
    if(t){ await sb.from('banners').update({is_active:t.dataset.a!=='true'}).eq('id',t.dataset.id); vBanners(); }
    if(d && confirm('حذف هذا البنر نهائياً؟')){
      await sb.from('banners').delete().eq('id',d.dataset.id); vBanners(); }
  };
}

async function vSubs(){
  const { data:s } = await sb.from('place_submissions').select('*')
    .eq('status','pending').order('created_at',{ascending:false});
  const LV={SEPARATE_PREP:['آمن','var(--green)','var(--greenLt)'],
    SHARED_PREP:['مشتركة','var(--amber)','var(--amberLt)'],
    UNKNOWN:['غير معروف','var(--grey)','var(--bg)']};
  $('#view').innerHTML=`<div class="card"><b>مساهمات تنتظر المراجعة (${(s||[]).length})</b>
    <table style="margin-top:14px"><thead><tr><th>المكان</th><th>المدينة</th><th>النوع</th>
    <th>التصنيف</th><th>الأطباق</th><th>الإجراء</th></tr></thead><tbody>
    ${(s||[]).map(r=>{const l=LV[r.claimed_safety];return `<tr>
      <td><b>${esc(r.name)}</b><div class="muted">${esc(r.note||'')}</div></td>
      <td>${esc(r.city)}</td><td>${esc(r.place_type)}</td>
      <td><span class="pill" style="color:${l[1]};background:${l[2]}">${l[0]}</span></td>
      <td class="muted">${esc((r.suggested_dishes||[]).join('، '))}</td>
      <td><button class="btn ap" data-id="${r.id}">اعتماد</button>
      <button class="btn dgr rj" data-id="${r.id}">رفض</button></td></tr>`;}).join('')
      ||'<tr><td colspan="6" class="muted">لا توجد مساهمات معلّقة</td></tr>'}
    </tbody></table></div>`;
  $('#view').onclick = async e => {
    const a=e.target.closest('.ap'), r=e.target.closest('.rj');
    if(!a && !r) return;
    if(a){ const { error } = await sb.rpc('approve_submission',{ p_sub_id:a.dataset.id });
      if(error) alert(error.message); vSubs(); }
    if(r){ const why=prompt('سبب الرفض؟'); if(!why) return;
      const { error } = await sb.rpc('reject_submission',{ p_sub_id:r.dataset.id, p_note:why });
      if(error) alert(error.message); vSubs(); }
  };
}

async function vPlaces(){
  const me = (await sb.auth.getUser()).data.user;
  const { data:mp } = await sb.from('profiles').select('role').eq('id',me.id).maybeSingle();
  const isAdmin = mp?.role === 'admin';
  const { data:p } = await sb.from('places')
    .select('id,name_ar,city,status,dishes_count,computed_safety_status,override_safety_status,override_reason,safe_experience_pct,safety_votes_count')
    .order('safety_votes_count',{ascending:false});
  // المنشور أولاً، والمؤرشف في الأسفل
  const P=(p||[]).slice().sort((a,b)=>
    (a.status==='published'?0:1)-(b.status==='published'?0:1));
  const N={SEPARATE_PREP:['آمن للسيلياك','var(--green)','var(--greenLt)'],
    SHARED_PREP:['تحقّق قبل الطلب','var(--amber)','var(--amberLt)'],
    UNKNOWN:['غير معروف','var(--grey)','var(--bg)']};
  $('#view').innerHTML=`<div class="card"><b>الأماكن</b>
    <p class="muted" style="margin:4px 0 14px">التجاوز اليدوي يُقفل التصنيف ويستوجب سبباً ·
      الأرشفة تُخفي المكان من التطبيق وتُبقي بياناته${isAdmin?' · الحذف نهائي ولا يُسترجع':''}</p>
    <table><thead><tr><th>المكان</th><th>المدينة</th><th>محسوب تلقائياً</th>
    <th>تجاوز يدوي</th><th>تجارب الأمان</th><th>الأمان</th><th>إدارة</th></tr></thead><tbody>
    ${P.map(x=>{const c=N[x.computed_safety_status],
      o=x.override_safety_status?N[x.override_safety_status]:null,
      arc=x.status!=='published';
      return `<tr${arc?' style="opacity:.55"':''}><td><b>${esc(x.name_ar)}</b>
      ${arc?`<span class="pill" style="color:var(--grey);background:var(--bg);margin-right:6px">مؤرشف</span>`:''}</td>
      <td>${esc(x.city)}</td>
      <td><span class="pill" style="color:${c[1]};background:${c[2]}">${c[0]}</span></td>
      <td>${o?`<span class="pill" style="color:${o[1]};background:${o[2]}">${o[0]}</span>
        <div class="muted">${esc(x.override_reason||'')}</div>`:'<span class="muted">—</span>'}</td>
      <td>${x.safe_experience_pct?x.safe_experience_pct+'٪ · '+x.safety_votes_count:'—'}</td>
      <td>${o?`<button class="btn sec clr" data-id="${x.id}">إلغاء التجاوز</button>`
        :`<button class="btn sec ovr" data-id="${x.id}">تجاوز</button>`}</td>
      <td><div class="row" style="gap:6px;flex-wrap:wrap">
        <button class="btn sec dsh" data-id="${x.id}" data-n="${esc(x.name_ar)}"
          >الأطباق${x.dishes_count?' · '+x.dishes_count:''}</button>
        <button class="btn sec arc" data-id="${x.id}" data-to="${arc?'published':'archived'}"
          >${arc?'إرجاع':'أرشفة'}</button>
        ${isAdmin?`<button class="btn dgr del" data-id="${x.id}">حذف</button>`:''}
      </div></td></tr>`;}).join('')}
    </tbody></table></div>`;
  $('#view').onclick = async e => {
    const o=e.target.closest('.ovr'), c=e.target.closest('.clr'),
      a=e.target.closest('.arc'), d=e.target.closest('.del'),
      k=e.target.closest('.dsh');
    if(k) return vDishes(k.dataset.id, k.dataset.n);
    if(o){
      const v=prompt('التصنيف الجديد:\n1 = آمن للسيلياك\n2 = تحقّق قبل الطلب\n3 = غير معروف');
      const map={'1':'SEPARATE_PREP','2':'SHARED_PREP','3':'UNKNOWN'};
      if(!map[v]) return;
      const why=prompt('سبب التجاوز (إلزامي):');
      if(!why||!why.trim()) return alert('السبب إلزامي');
      const { error } = await sb.from('places').update({override_safety_status:map[v],
        override_reason:why.trim(), override_by:(await sb.auth.getUser()).data.user.id })
        .eq('id',o.dataset.id);
      if(error) alert(error.message);
      vPlaces();
    }
    if(c && confirm('إرجاع التصنيف للحساب التلقائي؟')){
      await sb.from('places').update({override_safety_status:null,override_reason:null,
        override_by:null,override_at:null}).eq('id',c.dataset.id);
      vPlaces();
    }
    if(a){
      const to=a.dataset.to;
      if(!confirm(to==='archived'
        ? 'أرشفة المكان؟ يختفي من التطبيق وتبقى بياناته وتصويتاته، ويمكن إرجاعه.'
        : 'إرجاع المكان للتطبيق؟')) return;
      const { error } = await sb.from('places').update({status:to}).eq('id',a.dataset.id);
      if(error) return alert(error.message);
      vPlaces();
    }
    if(d) await delPlace(d.dataset.id);
  };
}

/// الحذف النهائي — معاينة من الخادم ثم تأكيد بكتابة الاسم
async function delPlace(id){
  const { data, error } = await sb.rpc('admin_delete_place',
    { p_place:id, p_confirm:false });
  if(error) return alert(error.message.includes('ADMIN_ONLY')
    ? 'الحذف النهائي متاح لمدير النظام فقط' : error.message);
  const typed = prompt(
    `سيُحذف نهائياً: ${data.name}\n\n`+
    `• ${data.dishes} طبقاً\n`+
    `• ${data.votes} تصويتاً من المستخدمين\n`+
    `• محفوظ عند ${data.saved} مستخدم\n\n`+
    `لا يمكن التراجع. للأرشفة بدل الحذف أغلق هذه النافذة واضغط «أرشفة».\n\n`+
    `اكتب اسم المكان للتأكيد:`);
  if(typed===null) return;
  if(typed.trim()!==String(data.name).trim())
    return alert('الاسم غير مطابق — أُلغي الحذف');
  const r = await sb.rpc('admin_delete_place',{ p_place:id, p_confirm:true });
  if(r.error) return alert(r.error.message);
  alert(`حُذف ${r.data.name}`);
  vPlaces();
}

/// أطباق مكان واحد — أرشفة وحذف
async function vDishes(placeId, placeName){
  const me = (await sb.auth.getUser()).data.user;
  const { data:mp } = await sb.from('profiles').select('role').eq('id',me.id).maybeSingle();
  const isAdmin = mp?.role === 'admin';
  const { data:D, error } = await sb.from('dishes')
    .select('id,name_ar,price,currency,status,dish_safety_status,safety_votes_count,ratings_count,avg_rating')
    .eq('place_id',placeId).order('name_ar');
  if(error) { $('#view').innerHTML=`<div class="card">${esc(error.message)}</div>`; return; }
  const N={SEPARATE_PREP:['آمن','var(--green)','var(--greenLt)'],
    SHARED_PREP:['تحقّق','var(--amber)','var(--amberLt)'],
    UNKNOWN:['غير معروف','var(--grey)','var(--bg)']};
  $('#view').innerHTML=`<div class="card">
    <div class="row" style="margin-bottom:4px">
      <button class="btn sec bk">رجوع للأماكن</button>
      <div class="sp"></div><b>أطباق ${esc(placeName)}</b></div>
    <p class="muted" style="margin:4px 0 14px">${(D||[]).length} طبقاً ·
      الأرشفة تُخفي الطبق من التطبيق وتُبقي تقييماته</p>
    ${(D||[]).length?`<table><thead><tr><th>الطبق</th><th>السعر</th><th>الأمان</th>
      <th>التقييم</th><th>تجارب</th><th>إدارة</th></tr></thead><tbody>
    ${D.map(x=>{const c=N[x.dish_safety_status]||N.UNKNOWN, arc=x.status!=='published';
      return `<tr${arc?' style="opacity:.55"':''}>
      <td><b>${esc(x.name_ar)}</b>${arc?`<span class="pill" style="color:var(--grey);background:var(--bg);margin-right:6px">مؤرشف</span>`:''}</td>
      <td>${x.price?esc(x.price)+' '+esc(x.currency||'ر.س'):'—'}</td>
      <td><span class="pill" style="color:${c[1]};background:${c[2]}">${c[0]}</span></td>
      <td>${x.ratings_count?Number(x.avg_rating||0).toFixed(1)+' · '+x.ratings_count:'—'}</td>
      <td>${x.safety_votes_count||0}</td>
      <td><div class="row" style="gap:6px;flex-wrap:wrap">
        <button class="btn sec darc" data-id="${x.id}" data-to="${arc?'published':'archived'}"
          >${arc?'إرجاع':'أرشفة'}</button>
        ${isAdmin?`<button class="btn dgr ddel" data-id="${x.id}">حذف</button>`:''}
      </div></td></tr>`;}).join('')}</tbody></table>`
      :'<p class="muted">لا أطباق لهذا المكان بعد</p>'}</div>`;
  $('#view').onclick = async e => {
    if(e.target.closest('.bk')) return vPlaces();
    const a=e.target.closest('.darc'), d=e.target.closest('.ddel');
    if(a){
      const to=a.dataset.to;
      if(!confirm(to==='archived'
        ? 'أرشفة الطبق؟ يختفي من التطبيق وتبقى تقييماته، ويمكن إرجاعه.'
        : 'إرجاع الطبق للتطبيق؟')) return;
      const { error } = await sb.from('dishes').update({status:to}).eq('id',a.dataset.id);
      if(error) return alert(error.message);
      vDishes(placeId, placeName);
    }
    if(d){
      const { data, error } = await sb.rpc('admin_delete_dish',
        { p_dish:d.dataset.id, p_confirm:false });
      if(error) return alert(error.message.includes('ADMIN_ONLY')
        ? 'الحذف النهائي متاح لمدير النظام فقط' : error.message);
      if(!confirm(`حذف «${data.name}» نهائياً؟\n\n`+
        `سيسقط معه ${data.votes} تصويتاً، ولا يمكن التراجع.\n`+
        `للإخفاء فقط استخدم «أرشفة».`)) return;
      const r = await sb.rpc('admin_delete_dish',{ p_dish:d.dataset.id, p_confirm:true });
      if(r.error) return alert(r.error.message);
      vDishes(placeId, placeName);
    }
  };
}
  async function vMod(){
  const me = (await sb.auth.getUser()).data.user;
  const { data:mp } = await sb.from('profiles').select('role').eq('id',me.id).maybeSingle();
  const isAdmin = mp?.role === 'admin';
  const [rp,st] = await Promise.all([
    sb.from('reports').select('*,places(name_ar)').eq('status','open').order('created_at',{ascending:false}),
    sb.rpc('admin_user_stats')]);
  const R = rp.data||[], s = (st.data||[])[0]||{};
  const K=[['إجمالي المستخدمين',s.total??0,'var(--green)'],
    ['مرضى سيلياك',s.celiac??0,'var(--green)'],
    ['محظورون',s.banned??0,'var(--red)'],
    ['الطاقم',s.admins??0,'var(--blue)'],
    ['جدد خلال ٧ أيام',s.new_7d??0,'var(--amber)']];

  $('#view').innerHTML=`
  <div class="card" style="margin-bottom:20px"><b>بلاغات تنتظر المراجعة (${R.length})</b>
    <p class="muted" style="margin:4px 0 14px">البلاغات الصحية لها أولوية</p>
    ${R.length?R.map(r=>`<div style="padding:14px 0;border-top:1px solid var(--border)">
      <div class="row" style="flex-wrap:wrap;margin-bottom:8px">
        <span class="pill" style="color:var(--red);background:var(--redLt)">${esc(r.reason)}</span>
        <span class="muted">${esc(r.places?.name_ar||'—')} · ${({vote:'تجربة',place:'مكان',photo:'صورة',user:'مستخدم'})[r.target_type]||''}</span></div>
      <div style="font-size:13px;margin-bottom:10px">${esc(r.detail||'')}</div>
      <div class="row" style="flex-wrap:wrap">
        <button class="btn dgr rd" data-id="${r.id}">حذف المحتوى</button>
        <button class="btn sec ri" data-id="${r.id}">تجاهل البلاغ</button></div></div>`).join('')
      :'<p class="muted">لا توجد بلاغات مفتوحة ✓</p>'}</div>

  <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:12px;margin-bottom:18px">
    ${K.map(k=>`<div class="card" style="padding:15px">
      <b style="font-size:24px;display:block;color:${k[2]}">${k[1]}</b>
      <span class="muted">${k[0]}</span></div>`).join('')}</div>

  ${isAdmin?`<div class="card" style="margin-bottom:18px">
    <b style="font-size:14px">ترقية مشرف جديد</b>
    <p class="muted" style="margin:5px 0 12px">
      لا يُنشأ الحساب من هنا — يسجّل الشخص من التطبيق أولاً ثم تُرقّيه ببريده.
      <b>مدير</b> يملك كل شيء، و<b>مشرف</b> يراجع المحتوى دون إدارة الأدوار.</p>
    <div class="row">
      <input id="pe" placeholder="البريد الإلكتروني" style="flex:2;min-width:190px">
      <select id="pr" style="flex:1;min-width:130px">
        <option value="moderator">مشرف</option>
        <option value="admin">مدير</option>
        <option value="user">مستخدم عادي</option></select>
      <button class="btn" id="pgo">تطبيق</button></div>
    <p id="pmsg" style="font-size:12px;margin-top:10px"></p></div>`:''}

  <div class="card">
    <div class="row" style="margin-bottom:14px">
      <b style="font-size:14px">المستخدمون</b><div class="sp"></div>
      <input id="uq" placeholder="ابحث بالاسم أو البريد…" style="max-width:260px"></div>
    <div id="utbl"><p class="muted">جارِ التحميل…</p></div></div>`;

  const RN={admin:'مدير',moderator:'مشرف',user:'مستخدم'};
  const fdate = d => d ? new Date(d).toLocaleDateString('ar-SA') : '—';

  async function loadUsers(q){
    const { data, error } = await sb.rpc('admin_list_users',{ p_search:q||null });
    if(error){ $('#utbl').innerHTML=`<p style="color:var(--red);font-size:12px">${esc(error.message)}</p>`; return; }
    const U=data||[];
    if(!U.length){ $('#utbl').innerHTML='<p class="muted">لا نتائج</p>'; return; }
    $('#utbl').innerHTML=`<table><thead><tr>
      <th>المستخدم</th><th>البريد</th><th>المدينة</th><th>الجنس</th><th>سيلياك</th>
      <th>أصوات</th><th>إضافات</th><th>الدور</th><th>التسجيل</th><th>آخر دخول</th>
      <th>الحالة</th><th>إجراء</th></tr></thead><tbody>
      ${U.map(u=>`<tr>
        <td><b>${esc(u.full_name||'مستخدم')}</b></td>
        <td class="muted" style="direction:ltr;text-align:right">${esc(u.email)}</td>
        <td>${esc(u.city||'—')}</td>
        <td>${u.gender==='male'?'ذكر':u.gender==='female'?'أنثى':'—'}</td>
        <td>${u.is_celiac?'<span class="pill" style="color:var(--green);background:var(--greenLt)">نعم</span>':'<span class="muted">—</span>'}</td>
        <td><b>${u.votes_count}</b></td><td><b>${u.subs_count}</b></td>
        <td>${RN[u.role]||u.role}</td>
        <td class="muted">${fdate(u.created_at)}</td>
        <td class="muted">${fdate(u.last_sign_in_at)}</td>
        <td>${u.is_banned
          ?'<span class="pill" style="color:var(--red);background:var(--redLt)">محظور</span>'
          :'<span class="pill" style="color:var(--green);background:var(--greenLt)">نشط</span>'}</td>
        <td>${!isAdmin?'<span class="muted">—</span>':`
          <button class="btn sec urn" data-id="${u.id}" data-n="${esc(u.full_name||'')}">اسم</button>
          ${u.id===me.id?'':`<button class="btn ${u.is_banned?'sec':'dgr'} ubn"
            data-id="${u.id}" data-b="${u.is_banned}">${u.is_banned?'رفع':'حظر'}</button>`}`}
        </td></tr>`).join('')}</tbody></table>`;
  }
  loadUsers('');

  let ut=null;
  $('#uq').oninput = e => { clearTimeout(ut); const v=e.target.value;
    ut=setTimeout(()=>loadUsers(v),350); };

  if(isAdmin) $('#pgo').onclick = async () => {
    const m=$('#pmsg'), em=$('#pe').value.trim();
    if(!em){ m.style.color='var(--red)'; m.textContent='اكتب البريد'; return; }
    m.style.color='var(--grey)'; m.textContent='جارِ التنفيذ…';
    const { error } = await sb.rpc('admin_set_role',{ p_email:em, p_role:$('#pr').value });
    if(error){ m.style.color='var(--red)'; m.textContent=error.message; return; }
    m.style.color='var(--green)'; m.textContent='✓ تم تحديث الدور';
    $('#pe').value=''; vMod();
  };

  $('#view').onclick = async e => {
    const d=e.target.closest('.rd'), i=e.target.closest('.ri'),
          b=e.target.closest('.ubn'), r=e.target.closest('.urn');
    if(!d && !i && !b && !r) return;
    if(d && confirm('إخفاء المحتوى المبلَّغ عنه من التطبيق وإغلاق البلاغ؟')){
      const x=R.find(q=>q.id===d.dataset.id);
      // التجربة تُزال والمكان يُؤرشف، وكلاهما يختفي من التطبيق ويمكن إرجاعه
      const del=x.target_type==='vote' ? await sb.from('votes').update({status:'removed'}).eq('id',x.target_id)
        : x.target_type==='place' ? await sb.from('places').update({status:'archived'}).eq('id',x.target_id) : {};
      if(del.error){ alert(del.error.message); return; }
      await sb.from('reports').update({status:'resolved',resolution:'حُذف المحتوى',
        resolved_by:me.id,resolved_at:new Date().toISOString()}).eq('id',d.dataset.id); vMod(); }
    if(i){ const x=R.find(q=>q.id===i.dataset.id);
      // تجربة حُجبت تلقائيًا ثم تبيّن أنها سليمة ترجع للنشر
      if(x.target_type==='vote') await sb.from('votes').update({status:'published'}).eq('id',x.target_id).eq('status','flagged');
      await sb.from('reports').update({status:'ignored',resolution:'بلاغ غير صحيح',
      resolved_by:me.id,resolved_at:new Date().toISOString()}).eq('id',i.dataset.id); vMod(); }
    if(b){ const ban=b.dataset.b!=='true';
      if(!confirm(ban?'حظر هذا المستخدم؟ لن يستطيع التصويت أو الإضافة.':'رفع الحظر؟')) return;
      const { error } = await sb.rpc('admin_set_ban',{ p_user:b.dataset.id, p_banned:ban });
      if(error) return alert(error.message);
      vMod(); }
    if(r){ const nm=prompt('الاسم الجديد:', r.dataset.n);
      if(nm===null || !nm.trim()) return;
      const { error } = await sb.rpc('admin_set_name',{ p_user:r.dataset.id, p_name:nm.trim() });
      if(error) return alert(error.message);
      loadUsers($('#uq').value); }
  };
}

async function vNotif(){
  const [cp,pl,us] = await Promise.all([
    sb.from('notification_campaigns').select('*').order('created_at',{ascending:false}),
    sb.from('places').select('id,name_ar').order('name_ar'),
    sb.from('profiles').select('id,is_celiac')]);
  const C=cp.data||[], P=pl.data||[], U=us.data||[];
  const ST={draft:['مسودة','var(--grey)','var(--bg)'],
    scheduled:['مجدولة','var(--amber)','var(--amberLt)'],
    sent:['مُرسلة','var(--green)','var(--greenLt)'],
    cancelled:['ملغاة','var(--red)','var(--redLt)']};
  $('#view').innerHTML=`
  <div class="warn" style="background:var(--amberLt);color:var(--amber)">
    ⏳ خدمة الإرسال (FCM) لم تُفعّل بعد — تحتاج مفتاح APNs من حساب آبل.
    الحملات تُحفظ الآن كاملةً وتُرسل فور التفعيل.</div>
  <div class="grid"><div>
    <div class="card" style="margin-bottom:20px"><b>حملة إشعار جديدة</b>
      <p class="muted" style="margin:4px 0 14px">تصل أجهزة المستخدمين المطابقين</p>
      <label class="muted">عنوان الإشعار</label>
      <input id="nt" placeholder="جرّب قائمة لوسين الجديدة">
      <label class="muted" style="display:block;margin-top:12px">نص الإشعار</label>
      <textarea id="nb" placeholder="مطعم لوسين أضاف ٦ أطباق آمنة معتمدة..."></textarea>
      <label class="muted" style="display:block;margin-top:12px">الجمهور المستهدف</label>
      <select id="na">
        <option value="all">الجميع (${U.length})</option>
        <option value="celiac_only">مرضى السيلياك فقط (${U.filter(u=>u.is_celiac).length})</option>
        <option value="city">حسب المدينة</option>
        <option value="saved_place">من حفظوا مكاناً معيّناً</option></select>
      <label class="muted" style="display:block;margin-top:12px">الوجهة عند الضغط</label>
      <select id="nd"><option value="none">لا شيء</option>
        ${P.map(p=>`<option value="${p.id}">صفحة — ${esc(p.name_ar)}</option>`).join('')}</select>
      <div class="row" style="margin-top:16px;flex-wrap:wrap">
        <button class="btn" id="nsave">حفظ الحملة</button>
        <button class="btn sec" disabled>إرسال — معطّل</button></div>
      <p id="nmsg" style="font-size:12px;margin-top:10px"></p></div>
    <div class="card"><b>الحملات (${C.length})</b>
      <table style="margin-top:12px"><thead><tr><th>العنوان</th><th>الجمهور</th>
      <th>الوصول المقدّر</th><th>الحالة</th><th></th></tr></thead><tbody>
      ${C.map(x=>{const s=ST[x.status]||ST.draft;return `<tr>
        <td><b>${esc(x.title_ar)}</b><div class="muted">${esc(x.body_ar).slice(0,50)}…</div></td>
        <td class="muted">${x.audience_type==='celiac_only'?'سيلياك':x.audience_type==='all'?'الجميع':esc(x.audience_type)}</td>
        <td>${x.estimated_reach}</td>
        <td><span class="pill" style="color:${s[1]};background:${s[2]}">${s[0]}</span></td>
        <td><button class="btn dgr cdel" data-id="${x.id}">حذف</button></td></tr>`;}).join('')
        ||'<tr><td colspan="5" class="muted">لا توجد حملات بعد</td></tr>'}
      </tbody></table></div></div>
  <div class="card"><b>الإشعارات التلقائية</b>
    <p class="muted" style="margin:4px 0 14px">يرسلها النظام بلا تدخل</p>
    ${[['تغيّر تصنيف مكان محفوظ','تنبيه صحي — لا يمكن للمستخدم إيقافه',true],
       ['قبول مكان أضافه المستخدم','',false],
       ['رفض مكان مع بيان السبب','',false],
       ['شكر عند بلوغ عدد تصويتات','',false],
       ['حملات تسويقية','بحد أقصى ٢ أسبوعياً',false]]
      .map((a,i)=>`<div style="padding:12px 0;border-top:${i?'1px solid var(--border)':'none'}">
      <b style="font-size:12.5px">${a[0]}</b>
      ${a[1]?`<div style="font-size:11px;color:${a[2]?'var(--red)':'var(--grey)'};margin-top:3px">${a[1]}</div>`:''}
      ${a[2]?'<div><span class="pill" style="color:var(--red);background:var(--redLt);margin-top:6px">مقفل دائماً</span></div>':''}
      </div>`).join('')}</div></div>`;
  const nm=(t,c)=>{const x=$('#nmsg');x.textContent=t;x.style.color=c;};
  $('#nsave').onclick = async () => {
    const t=$('#nt').value.trim(), b=$('#nb').value.trim();
    if(!t||!b) return nm('اكتب العنوان والنص','var(--red)');
    const aud=$('#na').value;
    const reach = aud==='celiac_only' ? U.filter(u=>u.is_celiac).length : U.length;
    const { error } = await sb.from('notification_campaigns').insert({
      title_ar:t, body_ar:b, audience_type:aud,
      deeplink_type:$('#nd').value==='none'?'none':'place',
      deeplink_value:$('#nd').value==='none'?null:$('#nd').value,
      status:'draft', estimated_reach:reach,
      created_by:(await sb.auth.getUser()).data.user.id });
    if(error) return nm(error.message,'var(--red)');
    nm('✓ حُفظت الحملة — ستُرسل فور تفعيل FCM','var(--green)');
    setTimeout(vNotif,900);
  };
  $('#view').onclick = async e => {
    const d=e.target.closest('.cdel');
    if(d && confirm('حذف هذه الحملة؟')){
      await sb.from('notification_campaigns').delete().eq('id',d.dataset.id); vNotif(); }
  };
}
TABS.push(['rules','الكلمات والمدن']);
render = function(){
  $('#ttl').textContent=TABS.find(t=>t[0]===tab)[1];
  $('#view').innerHTML='<p class="muted">جارِ التحميل…</p>';
  ({home:vHome,content:vContent,banners:vBanners,subs:vSubs,
    places:vPlaces,mod:vMod,notif:vNotif,rules:vRules})[tab]();
};

async function vRules(){
  const me = (await sb.auth.getUser()).data.user;
  const { data:mp } = await sb.from('profiles').select('role').eq('id',me.id).maybeSingle();
  const isAdmin = mp?.role === 'admin';
  const [bw,ct,held] = await Promise.all([
    sb.from('banned_words').select('*').order('created_at',{ascending:false}),
    sb.from('cities').select('*').order('sort_order').order('name_ar'),
    sb.from('place_submissions').select('id').eq('status','pending')]);
  const W=bw.data||[], C=ct.data||[], H=(held.data||[]).length;

  $('#view').innerHTML=`
  <div class="${H?'warn':'ok'}" style="${H?'':'background:var(--greenLt);color:var(--green)'}">
    ${H?`⚠ ${H} إضافة محجوزة بانتظارك في تبويب «المساهمات» — رُصدت فيها كلمة محظورة.`
       :'✓ لا توجد إضافات محجوزة — كل ما أضافه المستخدمون نُشر مباشرة.'}</div>

  <div class="grid">
    <div class="card"><b>الكلمات المحظورة (${W.length})</b>
      <p class="muted" style="margin:4px 0 14px">
        أي إضافة يكتب فيها المستخدم إحدى هذه الكلمات لا تُنشر، بل تُحجز للإشراف.
        الفحص يتجاهل التشكيل ويوحّد الهمزات والتاء المربوطة —
        لكنه يطابق الكلمة كوحدة، فأضف الصيغة الملتصقة والمفصولة إن لزم.</p>
      ${isAdmin?`<div class="row" style="margin-bottom:14px">
        <input id="bwv" placeholder="اكتب الكلمة…" style="flex:1;min-width:160px">
        <button class="btn" id="bwa">إضافة</button></div>
        <p id="bwm" style="font-size:12px;margin-bottom:10px"></p>`
        :'<p class="muted" style="margin-bottom:10px">الإضافة والحذف للمدير فقط</p>'}
      ${W.length?`<table><thead><tr><th>الكلمة</th><th>المعيار</th><th>الحالة</th>
        ${isAdmin?'<th>إجراء</th>':''}</tr></thead><tbody>
        ${W.map(w=>`<tr><td><b>${esc(w.word)}</b></td>
          <td class="muted">${esc(w.word_norm)}</td>
          <td>${w.is_active
            ?'<span class="pill" style="color:var(--red);background:var(--redLt)">نشطة</span>'
            :'<span class="pill" style="color:var(--grey);background:var(--bg)">موقوفة</span>'}</td>
          ${isAdmin?`<td>
            <button class="btn sec wt" data-id="${w.id}" data-a="${w.is_active}">${w.is_active?'إيقاف':'تفعيل'}</button>
            <button class="btn dgr wd" data-id="${w.id}">حذف</button></td>`:''}
          </tr>`).join('')}</tbody></table>`
        :'<p class="muted">لا توجد كلمات محظورة — كل الإضافات ستُنشر مباشرة</p>'}</div>

    <div class="card"><b>المدن (${C.length})</b>
      <p class="muted" style="margin:4px 0 14px">
        تظهر في التطبيق فوراً بلا تحديث. المستخدم يستطيع إضافة مدينة جديدة،
        ولا تتكرر لأن المطابقة تتم على المعيار — «جدة» و«جده» واحدة.</p>
      ${isAdmin?`<div class="row" style="margin-bottom:14px">
        <input id="ctv" placeholder="اسم المدينة…" style="flex:1;min-width:160px">
        <button class="btn" id="cta">إضافة</button></div>
        <p id="ctm" style="font-size:12px;margin-bottom:10px"></p>`:''}
      <table><thead><tr><th>المدينة</th><th>المعيار</th><th>الحالة</th>
        ${isAdmin?'<th>إجراء</th>':''}</tr></thead><tbody>
        ${C.map(c=>`<tr><td><b>${esc(c.name_ar)}</b></td>
          <td class="muted">${esc(c.name_norm)}</td>
          <td>${c.is_active
            ?'<span class="pill" style="color:var(--green);background:var(--greenLt)">ظاهرة</span>'
            :'<span class="pill" style="color:var(--grey);background:var(--bg)">مخفية</span>'}</td>
          ${isAdmin?`<td>
            <button class="btn sec ct" data-id="${c.id}" data-a="${c.is_active}">${c.is_active?'إخفاء':'إظهار'}</button>
            <button class="btn dgr cd" data-id="${c.id}" data-n="${esc(c.name_ar)}">حذف</button></td>`:''}
          </tr>`).join('')}</tbody></table></div>
  </div>`;

  if(isAdmin){
    const bwm=(t,c)=>{const x=$('#bwm');x.textContent=t;x.style.color=c;};
    $('#bwa').onclick = async () => {
      const v=$('#bwv').value.trim();
      if(!v) return bwm('اكتب الكلمة','var(--red)');
      const { error } = await sb.from('banned_words').insert({ word:v });
      if(error) return bwm(error.code==='23505'?'الكلمة مضافة مسبقاً':error.message,'var(--red)');
      vRules();
    };
    $('#bwv').onkeydown = e => { if(e.key==='Enter') $('#bwa').click(); };

    const ctm=(t,c)=>{const x=$('#ctm');x.textContent=t;x.style.color=c;};
    $('#cta').onclick = async () => {
      const v=$('#ctv').value.trim();
      if(!v) return ctm('اكتب اسم المدينة','var(--red)');
      const { error } = await sb.from('cities').insert({ name_ar:v, created_by:me.id });
      if(error) return ctm(error.code==='23505'?'المدينة مضافة مسبقاً':error.message,'var(--red)');
      vRules();
    };
    $('#ctv').onkeydown = e => { if(e.key==='Enter') $('#cta').click(); };
  }

  $('#view').onclick = async e => {
    const wt=e.target.closest('.wt'), wd=e.target.closest('.wd'),
          ct2=e.target.closest('.ct'), cd=e.target.closest('.cd');
    if(wt){ await sb.from('banned_words').update({is_active:wt.dataset.a!=='true'}).eq('id',wt.dataset.id); vRules(); }
    if(wd && confirm('حذف هذه الكلمة نهائياً؟')){
      await sb.from('banned_words').delete().eq('id',wd.dataset.id); vRules(); }
    if(ct2){ await sb.from('cities').update({is_active:ct2.dataset.a!=='true'}).eq('id',ct2.dataset.id); vRules(); }
    if(cd){
      if(!confirm('حذف «'+cd.dataset.n+'»؟ الأماكن المسجّلة فيها تبقى كما هي.\nالأفضل عادةً إخفاؤها بدل حذفها.')) return;
      const { error } = await sb.from('cities').delete().eq('id',cd.dataset.id);
      if(error) alert(error.message);
      vRules(); }
  
  };
}
// ــــ تفعيل الإرسال: يستبدل vNotif القديمة بنسخة تنادي دالة الإرسال ــــ
vNotif = async function(){
  const [cp,pl,dt] = await Promise.all([
    sb.from('notification_campaigns').select('*').order('created_at',{ascending:false}),
    sb.from('places').select('id,name_ar').order('name_ar'),
    sb.from('device_tokens').select('id,platform').eq('is_active',true)]);
  const C=cp.data||[], P=pl.data||[], D=dt.data||[];
  const ios=D.filter(d=>d.platform==='ios').length;
  const and=D.filter(d=>d.platform==='android').length;
  const ST={draft:['مسودة','var(--grey)','var(--bg)'],
    scheduled:['مجدولة','var(--amber)','var(--amberLt)'],
    sending:['جارِ الإرسال','var(--amber)','var(--amberLt)'],
    sent:['مُرسلة','var(--green)','var(--greenLt)'],
    failed:['فشلت','var(--red)','var(--redLt)'],
    cancelled:['ملغاة','var(--red)','var(--redLt)']};

  $('#view').innerHTML=`
  <div class="${D.length?'ok':'warn'}">
    ${D.length
      ? `✓ خدمة الإشعارات تعمل — <b>${D.length}</b> جهاز مسجّل (${ios} آيفون، ${and} أندرويد)`
      : '⚠ لا توجد أجهزة مسجّلة بعد — لن يصل الإشعار لأحد. افتح التطبيق وفعّل الإشعارات من «حسابي».'}
  </div>
  <div class="grid"><div>
    <div class="card" style="margin-bottom:20px"><b>حملة إشعار جديدة</b>
      <p class="muted" style="margin:4px 0 14px">تصل أجهزة المستخدمين المطابقين خلال ثوانٍ</p>
      <label class="muted">عنوان الإشعار</label>
      <input id="nt" placeholder="جرّب قائمة لوسين الجديدة">
      <label class="muted" style="display:block;margin-top:12px">نص الإشعار</label>
      <textarea id="nb" placeholder="مطعم لوسين أضاف ٦ أطباق آمنة معتمدة..."></textarea>
      <label class="muted" style="display:block;margin-top:12px">الجمهور المستهدف</label>
      <select id="na">
        <option value="all">الجميع</option>
        <option value="celiac_only">مرضى السيلياك فقط</option>
      </select>
      <label class="muted" style="display:block;margin-top:12px">الوجهة عند الضغط</label>
      <select id="nd"><option value="none">لا شيء</option>
        ${P.map(p=>`<option value="${p.id}">صفحة — ${esc(p.name_ar)}</option>`).join('')}</select>
      <div class="row" style="margin-top:16px;flex-wrap:wrap">
        <button class="btn" id="nsave">حفظ كمسودة</button>
        <button class="btn sec" id="nnow">حفظ وإرسال الآن</button></div>
      <p id="nmsg" style="font-size:12px;margin-top:10px"></p></div>
    <div class="card"><b>الحملات (${C.length})</b>
      <table style="margin-top:12px"><thead><tr><th>العنوان</th><th>الجمهور</th>
      <th>وصلت</th><th>الحالة</th><th>الإجراء</th></tr></thead><tbody>
      ${C.map(x=>{const s=ST[x.status]||ST.draft;return `<tr>
        <td><b>${esc(x.title_ar)}</b><div class="muted">${esc((x.body_ar||'').slice(0,45))}…</div></td>
        <td class="muted">${x.audience_type==='celiac_only'?'سيلياك':x.audience_type==='all'?'الجميع':esc(x.audience_type)}</td>
        <td><b>${x.sent_count||0}</b></td>
        <td><span class="pill" style="color:${s[1]};background:${s[2]}">${s[0]}</span></td>
        <td>${x.status==='sent'
          ? '<span class="muted">—</span>'
          : `<button class="btn csend" data-id="${x.id}">إرسال</button>`}
          <button class="btn dgr cdel" data-id="${x.id}">حذف</button></td></tr>`;}).join('')
        ||'<tr><td colspan="5" class="muted">لا توجد حملات بعد</td></tr>'}
      </tbody></table></div></div>
  <div class="card"><b>اختبار سريع</b>
    <p class="muted" style="margin:4px 0 12px">يرسل إشعاراً تجريبياً لكل الأجهزة المسجّلة</p>
    <button class="btn sec" id="ntest" style="width:100%">إرسال إشعار تجريبي</button>
    <p id="tmsg" style="font-size:12px;margin-top:10px"></p>
    <div style="border-top:1px solid var(--border);margin-top:16px;padding-top:14px">
      <b style="font-size:13px">الإشعارات التلقائية</b>
      <p class="muted" style="margin:4px 0 10px">يرسلها النظام بلا تدخل</p>
      ${[['تغيّر تصنيف مكان محفوظ','تنبيه صحي — لا يمكن إيقافه',true],
         ['نشر مكان أضافه المستخدم','',false],
         ['رفض مكان مع بيان السبب','',false]]
        .map((a,i)=>`<div style="padding:10px 0;border-top:${i?'1px solid var(--border)':'none'}">
        <b style="font-size:12.5px">${a[0]}</b>
        ${a[1]?`<div style="font-size:11px;color:${a[2]?'var(--red)':'var(--grey)'};margin-top:3px">${a[1]}</div>`:''}
        </div>`).join('')}
      <p class="muted" style="margin-top:8px">هذه لم تُبرمج بعد — تُضاف لاحقاً</p>
    </div></div></div>`;

  const nm=(t,c)=>{const x=$('#nmsg');x.textContent=t;x.style.color=c;};
  const tm=(t,c)=>{const x=$('#tmsg');x.textContent=t;x.style.color=c;};

  async function fire(id, msgFn){
    msgFn('جارِ الإرسال…','var(--grey)');
    const { data, error } = await sb.functions.invoke('send-push',{ body:{ campaign_id:id } });
    if(error){ msgFn('تعذّر الإرسال: '+error.message,'var(--red)'); return; }
    if(data?.error){ msgFn('خطأ: '+data.error,'var(--red)'); return; }
    msgFn(`✓ وصل ${data?.sent??0} جهاز`+
      ((data?.failed) ? ` · فشل ${data.failed}` : '')+
      ((data?.note) ? ` · ${data.note}` : ''),'var(--green)');
    setTimeout(vNotif,1400);
  }

  async function save(send){
    const t=$('#nt').value.trim(), b=$('#nb').value.trim();
    if(!t||!b) return nm('اكتب العنوان والنص','var(--red)');
    const { data, error } = await sb.from('notification_campaigns').insert({
      title_ar:t, body_ar:b, audience_type:$('#na').value,
      deeplink_type:$('#nd').value==='none'?'none':'place',
      deeplink_value:$('#nd').value==='none'?null:$('#nd').value,
      status:'draft', estimated_reach:D.length,
      created_by:(await sb.auth.getUser()).data.user.id }).select('id').single();
    if(error) return nm(error.message,'var(--red)');
    if(send){ await fire(data.id, nm); }
    else { nm('✓ حُفظت كمسودة','var(--green)'); setTimeout(vNotif,900); }
  }

  $('#nsave').onclick=()=>save(false);
  $('#nnow').onclick=()=>save(true);

  $('#ntest').onclick = async () => {
    tm('جارِ الإرسال…','var(--grey)');
    const { data, error } = await sb.functions.invoke('send-push',{
      body:{ title:'تجربة GlutPass 🌿', body:'وصلك الإشعار — كل شيء يعمل.' } });
    if(error) return tm('تعذّر: '+error.message,'var(--red)');
    if(data?.error) return tm('خطأ: '+data.error,'var(--red)');
    tm(`✓ وصل ${data?.sent??0} جهاز`+((data?.failed)?` · فشل ${data.failed}`:''),'var(--green)');
  };

  $('#view').onclick = async e => {
    const s=e.target.closest('.csend'), d=e.target.closest('.cdel');
    if(s){ if(!confirm('إرسال هذه الحملة الآن؟')) return; await fire(s.dataset.id, nm); }
    if(d && confirm('حذف هذه الحملة؟')){
      await sb.from('notification_campaigns').delete().eq('id',d.dataset.id); vNotif(); }
  };
};

sb.auth.getSession().then(({data})=>{ if(data.session) boot(); });
