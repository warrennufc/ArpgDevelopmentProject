const {chromium}=require('playwright');const serve=require('./serve');
(async()=>{const s=await serve();const port=s.address().port;
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const jobs=JSON.parse(process.argv[2]);
for(const j of jobs){const p=await b.newPage({viewport:{width:j.w||1600,height:j.h||900},deviceScaleFactor:1});
p.on('console',m=>{if(m.type()==='error')console.log('ERR',j.out,m.text())});p.on('pageerror',e=>console.log('PAGEERR',j.out,e.message));
await p.goto(`http://localhost:${port}/${j.page||'scene.html'}?${j.q}`);await p.waitForFunction('window.done===true',null,{timeout:40000});
await p.screenshot({path:require('path').join(process.env.OUT||'out',j.out)});console.log('wrote',j.out);await p.close();}
await b.close();s.close();})();
