{
const $=i=>document.getElementById(i);
const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const EXAM_NAMES=Object.keys(EXAMS);
const storage={get(k){try{return localStorage.getItem(k)}catch{return null}},set(k,v){try{localStorage.setItem(k,v)}catch{}}};
const WINDOW=7, SHORT=6;
const n1=x=>String(+x.toFixed(1));
const n2=x=>String(+x.toFixed(2));
const pct=(c,w)=>c+w?n1(c/(c+w)*100)+'%':'–';
const iso=d=>[d.getFullYear(),d.getMonth()+1,d.getDate()].map(n=>String(n).padStart(2,'0')).join('-');
const day=s=>{const[y,m,d]=s.split('-').map(Number);return new Date(y,m-1,d)};
const nice=s=>day(s).toLocaleDateString('en-IN',{day:'numeric',month:'short'});
const ago=n=>{const d=new Date();d.setDate(d.getDate()-n);return iso(d)};

const mk=(exam,rows)=>rows.map(([label,n,...a])=>{const t={id:'s-'+exam+label,exam,label,date:ago(n),at:-n};
  subjectsOf(exam).forEach(([k],i)=>{const c=a[i*2],w=a[i*2+1];t[k]={m:c*2-w*.5,c,w}});return t});
const SAMPLE=[...mk('SSC CGL Tier 1',[
  ['T-37',26,15,6,11,8,12,7,16,5],['T-38',22,16,6,12,9,11,8,17,5],['T-39',18,17,5,11,9,13,7,17,4],
  ['T-40',14,18,5,13,8,12,6,18,5],['T-41',10,17,4,14,8,14,7,19,4],['T-42',6,19,4,13,7,13,6,18,3],
  ['T-43',3,20,3,15,8,15,6,20,4],['T-44',2,19,4,16,6,14,7,20,3],['T-45',1,21,3,16,7,17,5,21,3]]),
 ...mk('SSC CHSL Tier 1',[['C-01',20,16,5,12,7,13,6,17,4],['C-02',12,17,5,13,8,14,6,18,4],['C-03',5,19,4,14,6,15,5,19,3]])];

let mine=[],phase='loading',hideSample=storage.get('pt-hide')==='1';
let exam=EXAM_NAMES.includes(storage.get('pt-exam'))?storage.get('pt-exam'):EXAM_NAMES[0],view='overall',all=false,form=null,opener=null;

const subjects=()=>subjectsOf(exam);
const views=()=>[['overall','Overall'],...subjects()];
const maxOf=(e,v='overall')=>subjectsOf(e).reduce((s,[k,,m])=>v==='overall'||v===k?s+m:s,0);
const rules=e=>`Maximum: ${maxOf(e)} marks · Correct: +${EXAMS[e].correct} per question · Wrong: −${EXAMS[e].wrong} per question · Unattempted: 0`;

const sampling=()=>phase==='ready'&&!mine.length&&!hideSample;
const tests=()=>(sampling()?SAMPLE:mine).filter(t=>t.exam===exam).sort((a,b)=>b.date.localeCompare(a.date)||b.at-a.at);
const cell=(t,v=view)=>v!=='overall'?t[v]:subjectsOf(t.exam).reduce((s,[k])=>({m:s.m+t[k].m,c:s.c+t[k].c,w:s.w+t[k].w}),{m:0,c:0,w:0});
const sum=(a,f)=>a.reduce((s,x)=>s+f(x),0);
const name=v=>views().find(x=>x[0]===v)[1];
const plural=n=>n+(n===1?' test':' tests');

$('exam').innerHTML=EXAM_NAMES.map(e=>`<option>${e}</option>`).join('');
const buildTabs=()=>{$('tabs').innerHTML=views().map(([k,l])=>`<button type="button" data-v="${k}">${l}</button>`).join('')};

let drawn;
function render(){
  drawn=iso(new Date());
  const T=tests(),L=T.slice(0,WINDOW),over=view==='overall',max=maxOf(exam,view),nm=name(view);
  const C=L.map(t=>cell(t)),avg=L.length?sum(C,c=>c.m)/L.length:null,c=sum(C,x=>x.c),w=sum(C,x=>x.w);
  const span=L.length%WINDOW?`Across ${plural(L.length)}`:`Across latest ${WINDOW} tests`;
  $('exam').value=exam;
  for(const b of $('tabs').querySelectorAll('button'))b.setAttribute('aria-pressed',b.dataset.v===view);
  $('crumb').textContent=`${exam} / ${over?'Overview':nm}`;
  $('rules').textContent=rules(exam);
  $('title').textContent=over?'Performance overview':nm+' performance';

  const subAvg=subjects().map(([k,l,m])=>({l,m,v:L.length?sum(L,t=>t[k].m)/L.length:null}));
  let lead=over?`Track your ${exam} preparation and improvement.`:`Track your ${nm} marks, accuracy and answer analysis.`;
  if(L.length&&!over){const best=[...L].sort((a,b)=>b[view].m-a[view].m)[0];lead=`Your best recent ${nm} score is ${n2(best[view].m)} of ${max}, in ${best.label}.`}
  $('lead').textContent=lead;

  const note=$('note');note.hidden=true;
  if(phase==='loading'){note.hidden=false;note.textContent='Loading your results…'}
  else if(phase==='error'){note.hidden=false;note.textContent='Your saved results could not be loaded. Quit PrepTrack and open it again.'}
  else if(sampling()){note.hidden=false;note.innerHTML=`<span>${T.length?'These are sample results. Your first saved test replaces them.':'No samples for this exam. Samples are showing under SSC CGL Tier 1 and SSC CHSL Tier 1.'}</span><button class="link" id="hide">Hide samples</button>`}
  else if(!mine.length&&hideSample){note.hidden=false;note.innerHTML='<button class="link" id="show">Show sample results</button>'}

  const diff=T.length>1?cell(T[0]).m-cell(T[1]).m:null;
  $('kpis').innerHTML=[
    ['Average marks','M4 12l8-8M6 4h6v6',avg===null?'–':`${n1(avg)} <small>/ ${max}</small>`,span],
    ['Latest score','M8 2.5a5.5 5.5 0 100 11 5.5 5.5 0 000-11zM8 7.5v1',T.length?`${n2(cell(T[0]).m)} <small>/ ${max}</small>`:'–',diff===null?'Most recent test':diff===0?`Same as ${esc(T[1].label)}`:`${n2(Math.abs(diff))} ${diff>0?'more':'less'} than ${esc(T[1].label)}`],
    ['Accuracy','M8 2.5a5.5 5.5 0 100 11 5.5 5.5 0 000-11zM8 5.5a2.5 2.5 0 100 5 2.5 2.5 0 000-5z',L.length?pct(c,w):'–','Correct ÷ attempted'],
    ['Correct / Wrong','M3.5 8.5l3 3 6-7',L.length?`${c} <small>/ ${w}</small>`:'–',span]
  ].map(([a,p,b,d])=>`<div class="panel"><dt>${a}</dt><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${p}"/></svg><dd>${b}</dd><span>${d}</span></div>`).join('');

  $('tt').textContent=nm+' marks trend';
  $('ts').textContent=`Latest ${plural(L.length)} · marks out of ${max}`;
  draw();

  const bar=(l,p,v)=>`<div class="bar"><span>${l}</span><div class="track"><i style="width:${p}%"></i></div><b>${v}</b></div>`;
  const dots=(l,x)=>`<div><span class="muted">${esc(l)}</span><p role="img" aria-label="${x.c} correct, ${x.w} wrong">${'<i></i>'.repeat(Math.min(x.c,100))}${'<i class="w"></i>'.repeat(Math.min(x.w,100))}</p></div>`;
  const key='<div class="key"><span><i></i>Correct</span><span><i class="w"></i>Wrong</span></div>';
  $('side').innerHTML=over
    ?`<div><h2 style="margin:0">Module-wise snapshot</h2><p class="sub">Average marks in latest ${WINDOW} tests</p></div><div class="bars">${subAvg.map(s=>bar(s.l,s.v===null?0:s.v/s.m*100,`${s.v===null?'–':n1(s.v)} <small>/ ${s.m}</small>`)).join('')}</div>`
      +(T.length?`<h2>Answer sheet, ${esc(T[0].label)}</h2><div class="omr">${subjects().map(([k,l])=>dots(l,T[0][k])).join('')}</div>${key}`:'')
    :`<div><h2 style="margin:0">Answer analysis</h2><p class="sub">${L.length?'Answers, '+span.toLowerCase():'Answers in your latest tests'}</p></div><div class="bars">${bar('Correct',c+w?c/(c+w)*100:0,c)}${bar('Wrong',c+w?w/(c+w)*100:0,w)}${bar('Accuracy',c+w?c/(c+w)*100:0,pct(c,w))}</div>`
      +(L.length?`<h2>Answer sheets by test</h2><div class="omr">${L.map(t=>dots(t.label,t[view])).join('')}</div>${key}`:'');

  const rows=all?T:T.slice(0,SHORT);
  $('hist').innerHTML=`<div class="ph"><div><h2>Recent test history</h2><p>${T.length&&!sampling()?'Select a test to edit or delete it.':'Latest attempts for this exam'}</p></div><span class="muted">${plural(T.length)}</span></div>`
    +`<table><thead><tr><th>Test</th><th>Date</th>${over?subjects().map(s=>`<th class="sub-col">${s[1]}</th>`).join(''):''}<th>Marks / ${max}</th><th>Accuracy</th><th>Correct / wrong</th></tr></thead><tbody>${T.length?rows.map(t=>{const x=cell(t);
      return`<tr><td>${sampling()?esc(t.label):`<button class="link" data-id="${esc(t.id)}">${esc(t.label)}</button>`}</td><td>${nice(t.date)}</td>${over?subjects().map(([k])=>`<td class="sub-col">${n2(t[k].m)}</td>`).join(''):''}<td class="m">${n2(x.m)}</td><td>${pct(x.c,x.w)}</td><td>${x.c} / ${x.w}</td></tr>`}).join(''):`<tr><td class="none" colspan="${over?subjects().length+5:5}">${phase==='loading'?'Loading your results…':phase==='error'?'Your saved results could not be loaded.':'No tests recorded yet. Add your first result.'}</td></tr>`}</tbody></table>`
      +(T.length>SHORT?`<button class="link" id="more">${all?'Show fewer':`Show all ${T.length} tests`}</button>`:'');

  const days=new Set(T.map(t=>t.date));let k=days.has(ago(0))?0:1,streak=0;while(days.has(ago(k++)))streak++;
  const oa=L.length?n1(sum(L,t=>cell(t,'overall').m)/L.length):'–';
  $('prof').innerHTML=[['Day streak',`${streak} <span aria-hidden="true">🔥</span>`],['Tests taken',T.length],['Avg. marks',oa]].map(([a,b])=>`<div><dt>${a}</dt><dd>${b}</dd></div>`).join('');
}

let pts=[];
function draw(){
  const box=$('plot'),L=tests().slice(0,WINDOW).reverse(),W=box.clientWidth,H=box.clientHeight,max=maxOf(exam,view);
  pts=[];
  if(!L.length){box.innerHTML=phase!=='ready'?'':'<div class="empty"><b>No test data yet</b><span class="muted">Add your first test result to see your performance graph.</span><button class="btn quiet" data-add>Add test result</button></div>';return}
  const V=L.map(t=>cell(t).m),step=[5,10,20,50].find(s=>max/s<=13);
  let lo=Math.max(0,Math.floor((Math.min(...V)-step*.4)/step)*step),hi=Math.min(max,Math.ceil((Math.max(...V)+step*.6)/step)*step);
  if(hi-lo<step*2){lo=Math.max(0,hi-step*2);hi=Math.min(max,lo+step*2)}
  const inc=(hi-lo)/step>5?step*2:step,l=34,r=30,t=28,b=48;
  const x=i=>L.length===1?(l+W-r)/2:l+22+i*(W-l-r-22)/(L.length-1),y=v=>t+(hi-v)/(hi-lo)*(H-t-b);
  let g='';for(let v=lo;v<=hi;v+=inc)g+=`<line x1="${l}" x2="${W}" y1="${y(v)}" y2="${y(v)}" stroke="var(--line)"/><text x="${l-10}" y="${y(v)+4}" text-anchor="end">${v}</text>`;
  pts=L.map((q,i)=>({x:x(i),y:y(V[i]),q,v:V[i]}));
  const last=pts.length-1,cut=W<430?5:8;
  box.innerHTML=`<svg role="img" aria-label="${esc(name(view))} marks by test: ${pts.map(p=>esc(p.q.label)+' '+n2(p.v)).join(', ')}">${g}
    <polyline points="${pts.map(p=>p.x+','+p.y).join(' ')}" fill="none" stroke="var(--teal)" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>
    ${pts.map((p,i)=>{const dip=i>0&&i<last&&pts[i-1].y<p.y&&pts[i+1].y<p.y&&p.y+22<=H-b;
      return`<circle cx="${p.x}" cy="${p.y}" r="${i===last?6:4}" fill="${i===last?'var(--teal)':'var(--surface)'}" stroke="var(--teal)" stroke-width="2"/>
      <text class="${i===last?'now':'val'}" x="${p.x}" y="${p.y+(dip?22:-13)}" text-anchor="middle">${n2(p.v)}</text>
      <text class="val" x="${p.x}" y="${H-22}" text-anchor="middle">${esc(p.q.label.length>cut?p.q.label.slice(0,cut-1)+'…':p.q.label)}</text>${W>430||i%2===last%2?`<text x="${p.x}" y="${H-4}" text-anchor="middle">${nice(p.q.date)}</text>`:''}`}).join('')}</svg><div class="tip" id="tip"></div>`;
}
$('plot').addEventListener('pointermove',e=>{
  const tip=$('tip');if(!tip||!pts.length)return;
  const R=$('plot').getBoundingClientRect(),px=e.clientX-R.left,p=pts.reduce((a,b)=>Math.abs(b.x-px)<Math.abs(a.x-px)?b:a),c=cell(p.q);
  tip.innerHTML=`<b>${esc(p.q.label)}, ${nice(p.q.date)}</b><br>`+(view==='overall'?subjects().map(([k,l])=>`${l} ${n2(p.q[k].m)}`).join('<br>'):`${c.c} correct, ${c.w} wrong`)+`<br>${pct(c.c,c.w)} accuracy`;
  const right=p.x+16+tip.offsetWidth>R.width;
  tip.style.left=(right?p.x-16-tip.offsetWidth:p.x+16)+'px';
  tip.style.top=Math.max(0,Math.min(R.height-tip.offsetHeight,p.y-tip.offsetHeight/2))+'px';tip.style.opacity=1});
$('plot').addEventListener('pointerleave',()=>{if($('tip'))$('tip').style.opacity=0});

let changes=0;
const unsaved=on=>webkit.messageHandlers.unsaved.postMessage(on);
const load=async()=>{
  const before=changes;
  try{const list=await api.list();if(before!==changes||phase==='ready'&&JSON.stringify(list)===JSON.stringify(mine))return;mine=list;phase='ready'}
  catch{if(phase!=='ready')phase='error'}
  render();
};
addEventListener('focus',()=>{if(drawn!==iso(new Date()))render();load()});

const fieldsOf=max=>[['m','Marks',`0–${max}`,max,.25],['c','Correct','0',100,1],['w','Wrong','0',100,1]];
const F=fieldsOf(0);
const inputs=()=>[...$('form').querySelectorAll('input')];
const buildMarks=()=>{$('marks').innerHTML='<span></span>'+F.map(f=>`<span>${f[1]}</span>`).join('')+'<span style="text-align:right">Acc.</span>'
  +subjectsOf(form.exam).map(([k,l,max])=>`<b>${l}</b>${fieldsOf(max).map(([f,n,p,m,s])=>`<input id="f-${k}-${f}" type="number" inputmode="${s<1?'decimal':'numeric'}" min="0" max="${m}" step="${s}" placeholder="${p}" aria-label="${l} ${n.toLowerCase()}">`).join('')}<output id="f-${k}-a"></output>`).join('')};
const clearErrors=()=>inputs().forEach(i=>{i.removeAttribute('aria-invalid');i.removeAttribute('aria-describedby')});
const val=(k,f)=>{const s=$(`f-${k}-${f}`).value.trim();return s===''?null:+s};
function live(){
  let tot=0,any=false;
  for(const[k]of subjectsOf(form.exam)){const m=val(k,'m'),c=val(k,'c'),w=val(k,'w');if(m!==null){tot+=m;any=true}
    $(`f-${k}-a`).textContent=c!==null&&w!==null&&c+w?Math.round(c/(c+w)*100)+'%':'–'}
  $('f-total').textContent=(any?n2(tot):'–')+' / '+maxOf(form.exam)}
function openForm(t){
  form={id:t?t.id:'t'+Date.now().toString(36)+Math.random().toString(36).slice(2,6),at:t?t.at:Date.now(),exam:t?t.exam:exam,version:t?t.version:0};opener=document.activeElement;
  buildMarks();$('f-rules').textContent=rules(form.exam);
  $('form').reset();$('err').textContent='';clearErrors();$('save').disabled=false;
  const edit=!!t;
  $('ft').textContent=edit?'Edit test result':'Add test result';$('fs').textContent=`${form.exam}. Marks and answer counts for each subject.`;
  $('del').hidden=!edit;$('save').textContent=edit?'Save changes':'Save test result';
  $('f-date').max=iso(new Date());$('f-date').value=t?t.date:iso(new Date());
  if(t){$('f-label').value=t.label;for(const[k]of subjectsOf(form.exam))for(const[f]of F)$(`f-${k}-${f}`).value=t[k][f]}
  live();if(!$('dlg').open)$('dlg').showModal();$('f-label').focus()}
const closeForm=()=>$('dlg').close();
$('dlg').addEventListener('close',()=>{form=null;unsaved(false);(opener?.isConnected&&opener!==document.body?opener:$('add')).focus()});
$('dlg').addEventListener('pointerdown',e=>{if(e.target===$('dlg')&&!inputs().some(i=>i.type==='number'&&i.value))closeForm()});
$('form').addEventListener('input',e=>{unsaved(true);e.target.removeAttribute('aria-invalid');live()});
$('close').onclick=$('cancel').onclick=closeForm;
$('add').onclick=()=>openForm();
const store=async t=>{const saved=await api.save(t);changes++;mine=[...mine.filter(x=>x.id!==t.id),saved];render()};
$('form').addEventListener('submit',async e=>{
  e.preventDefault();
  const bad=[];const fail=(el,msg)=>{el.setAttribute('aria-invalid','true');bad.push([el,msg])};
  clearErrors();
  const label=$('f-label').value.trim(),date=$('f-date').value;
  if(!label)fail($('f-label'),'Give this test a number or label.');
  if(!date||date>iso(new Date()))fail($('f-date'),'Choose a test date that is today or earlier.');
  for(const[k,l,max]of subjectsOf(form.exam))for(const[f,n,,m]of fieldsOf(max)){const i=$(`f-${k}-${f}`),v=val(k,f);
    if(v===null||i.validity.badInput)fail(i,`Enter ${l} ${n.toLowerCase()}. Use 0 if there were none.`);
    else if(v<0||v>m)fail(i,`${l} ${n.toLowerCase()} must be between 0 and ${m}.`);
    else if(f!=='m'&&v%1)fail(i,`${l} ${n.toLowerCase()} must be a whole number.`)}
  if(bad.length){$('err').textContent=bad[0][1];bad[0][0].setAttribute('aria-describedby','err');bad[0][0].focus();return}
  const f=form,edit=f.version>0,t={id:f.id,version:f.version,exam:f.exam,label,date,at:f.at};
  for(const[k]of subjectsOf(f.exam))t[k]={m:val(k,'m'),c:val(k,'c'),w:val(k,'w')};
  $('save').disabled=true;$('err').textContent='';
  try{
    await store(t);
    if(form===f)closeForm();
    toast(edit?`${label} updated`:`${label} saved`);
  }catch(e){
    if(form===f)$('err').textContent=e.message;
    else toast(`${label} was not saved`);
  }
  if(form===f||!form)$('save').disabled=false});
$('del').onclick=async()=>{
  const f=form,t=mine.find(x=>x.id===f.id);
  if(!t){$('err').textContent='This test was already deleted.';return}
  try{
    await api.remove(t.id);changes++;
    mine=mine.filter(x=>x.id!==t.id);
    render();
    if(form===f)closeForm();
    toast(`${t.label} deleted`,async()=>{try{await store({...t,version:0})}catch{toast(`${t.label} could not be restored`)}});
  }catch(e){if(form===f)$('err').textContent=e.message}
};
let tm;function toast(msg,undo){const b=$('toast').lastElementChild;$('toast').firstElementChild.textContent=msg;b.hidden=!undo;b.onclick=()=>{$('toast').classList.remove('open');undo()};
  $('toast').classList.add('open');clearTimeout(tm);tm=setTimeout(()=>$('toast').classList.remove('open'),undo?8000:3000)}

$('tabs').addEventListener('click',e=>{const b=e.target.closest('button');if(!b||b.dataset.v===view)return;view=b.dataset.v;all=false;render()});
$('exam').onchange=e=>{exam=e.target.value;all=false;if(!views().some(v=>v[0]===view))view='overall';buildTabs();storage.set('pt-exam',exam);render()};
const pop=o=>{$('pop').classList.toggle('open',o);$('me').setAttribute('aria-expanded',o)};
$('me').onclick=()=>pop(!$('pop').classList.contains('open'));
const showFace=()=>{const face=storage.get('pt-face');if(face)for(const image of document.querySelectorAll('.face'))image.src=face};
$('change').onclick=()=>$('file').click();
$('file').onchange=async()=>{
  const file=$('file').files[0];$('file').value='';
  if(!file)return;
  const url=URL.createObjectURL(file);
  try{
    const image=new Image();image.src=url;await image.decode();
    const size=Math.min(image.naturalWidth,image.naturalHeight),canvas=document.createElement('canvas');
    canvas.width=canvas.height=256;
    const paint=canvas.getContext('2d');paint.fillStyle='#fdfaf2';paint.fillRect(0,0,256,256);
    paint.drawImage(image,(image.naturalWidth-size)/2,(image.naturalHeight-size)/2,size,size,0,0,256,256);
    localStorage.setItem('pt-face',canvas.toDataURL('image/jpeg',.88));
    showFace();toast('Profile picture changed');
  }catch{toast('That picture could not be used. Try another one.')}
  finally{URL.revokeObjectURL(url)}
};
showFace();
addEventListener('keydown',e=>{if(e.key==='Escape'&&$('pop').classList.contains('open')){pop(false);$('me').focus()}});
document.addEventListener('pointerdown',e=>{if(!e.target.closest('#pop,#me'))pop(false)});
document.querySelector('main').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;
  if(b.dataset.id){const t=mine.find(x=>x.id===b.dataset.id);if(t)openForm(t)}
  else if('add'in b.dataset)openForm();
  else if(b.id==='more'){all=!all;render();$('more')?.focus()}
  else if(b.id==='hide'||b.id==='show'){hideSample=b.id==='hide';storage.set('pt-hide',hideSample?'1':'0');render();($('hide')||$('show'))?.focus()}});
new ResizeObserver(draw).observe($('plot'));

buildTabs();render();load();
}
