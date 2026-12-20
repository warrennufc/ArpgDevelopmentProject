const http=require('http'),fs=require('fs'),path=require('path');
const root=__dirname;
module.exports=()=>new Promise(r=>{const s=http.createServer((q,res)=>{let p=path.join(root,decodeURIComponent(q.url.split('?')[0]));
if(!fs.existsSync(p)){res.statusCode=404;return res.end();}
const ext=path.extname(p);res.setHeader('Content-Type',ext==='.js'?'text/javascript':ext==='.html'?'text/html':'application/octet-stream');fs.createReadStream(p).pipe(res);}).listen(0,()=>r(s));});
