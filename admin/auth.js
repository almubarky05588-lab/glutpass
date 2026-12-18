// شاشة الدخول — معزولة عن بقية اللوحة
import { sb } from './client.js';
const $ = s => document.querySelector(s);

$('#go').onclick = async () => {
  $('#lerr').textContent='';
  const { error } = await sb.auth.signInWithPassword({
    email:$('#em').value.trim(), password:$('#pw').value });
  if (error) { $('#lerr').textContent = error.message || 'تعذّر الدخول'; return; }
  // الجلسة محفوظة، وإعادة التحميل تُقلع اللوحة من app.js
  location.reload();
};
$('#pw').onkeydown = e => { if(e.key==='Enter') $('#go').click(); };
$('#out').onclick = async () => { await sb.auth.signOut(); location.reload(); };

export {};
