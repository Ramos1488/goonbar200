String remoteHtml(String pin) => _html.replaceAll('__PIN__', pin);

const _html = r'''<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>GoonBar200 remote</title>
<style>
body{font-family:system-ui,sans-serif;background:#0b0b0f;color:#fff;margin:auto;padding:16px;max-width:560px}
h2{margin:8px 0 2px}small{color:#8a8a99}
button{background:#b4ff3c;color:#000;border:0;border-radius:16px;padding:14px 20px;font-size:22px;margin:4px;cursor:pointer}
input[type=text]{width:100%;box-sizing:border-box;padding:12px;border-radius:12px;border:0;background:#1c1c24;color:#fff;margin:10px 0;font-size:16px}
input[type=range]{width:100%}
ul{padding:0}
li{display:flex;align-items:center;gap:8px;padding:8px 0;border-bottom:1px solid #222;list-style:none}
li span{flex:1;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
</style></head><body>
<h2 id="t">…</h2><small id="a"></small>
<input type="range" id="s" min="0" max="1000" value="0">
<div style="text-align:center"><button onclick="c('prev')">⏮</button><button id="p" onclick="c(S.playing?'pause':'resume')">▶</button><button onclick="c('next')">⏭</button></div>
<div>🔊<input type="range" id="v" min="0" max="100" value="100" onchange="c('volume',{v:this.value/100})"></div>
<input type="text" id="q" placeholder="Search library and add to queue" oninput="f()">
<ul id="l"></ul>
<script>
const P='__PIN__';let S={},L=[];
async function c(cmd,x){try{const r=await fetch('/?pin='+P,{method:'POST',body:JSON.stringify(Object.assign({cmd:cmd},x||{}))});S=await r.json();ui()}catch(e){}}
function ui(){t.textContent=S.title||'Nothing playing';a.textContent=S.artist||'';s.value=S.dur?S.pos*1000/S.dur:0;p.textContent=S.playing?'⏸':'▶';if(S.vol!==undefined)v.value=Math.round(S.vol*100)}
async function poll(){try{S=await(await fetch('/state?pin='+P)).json();ui()}catch(e){}}
setInterval(poll,1000);poll();
fetch('/library?pin='+P).then(r=>r.json()).then(j=>{L=j.items||[];f()}).catch(()=>{});
function f(){const k=q.value.toLowerCase();l.innerHTML='';L.filter(x=>(x.t+' '+x.a).toLowerCase().includes(k)).slice(0,80).forEach(x=>{const e=document.createElement('li');const n=document.createElement('span');n.textContent=x.t+(x.a?' - '+x.a:'');const b=document.createElement('button');b.textContent='+';b.onclick=()=>c('enqueue',{i:x.i});e.append(n,b);l.appendChild(e)})}
s.onchange=()=>c('seek',{ms:Math.round(S.dur*s.value/1000)});
</script></body></html>''';
