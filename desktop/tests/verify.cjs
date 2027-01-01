const http=require('node:http');
const verifyClient=require('./client.cjs');
const path=require('node:path');
const {spawn,execFileSync}=require('node:child_process');
const assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..');
let ready=false, seen=[], child, out='';
function req(port,route,method='GET',body,extra={}){return new Promise((resolve,reject)=>{const data=body?JSON.stringify(body):'';const r=http.request({host:'127.0.0.1',port,path:route,method,headers:{'X-Vanta-Client':'1',...(data?{'Content-Type':'application/json','Content-Length':Buffer.byteLength(data)}:{}),...extra}},res=>{let text='';res.on('data',c=>text+=c);res.on('end',()=>resolve({status:res.statusCode,text,headers:res.headers}));});r.on('error',reject);r.end(data);});}
const fixture=http.createServer((q,s)=>{let body='';q.on('data',c=>body+=c);q.on('end',()=>{s.setHeader('Content-Type','application/json');if(q.url==='/api/tags'){s.end(JSON.stringify({models:ready?[{name:'qwen3:4b-instruct'}]:[]}));return;}if(q.url==='/api/chat'){const data=JSON.parse(body);seen.push(data);s.end(JSON.stringify({message:{role:'assistant',content:seen.length===1?'Hello from the fixture.':'Follow-up received: '+data.messages.filter(m=>m.role==='user').map(m=>m.content).join(' | ')}}));return;}s.writeHead(404);s.end('{}');});});
const delay=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 await new Promise((resolve,reject)=>{fixture.once('error',reject);fixture.listen(11434,'127.0.0.1',resolve);});
 child=spawn('cmd.exe',['/d','/s','/c','""Start Vanta.cmd" -NoBrowser -Port 17849"'],{cwd:root,windowsHide:true,windowsVerbatimArguments:true});
 child.stdout.on('data',c=>out+=c);child.stderr.on('data',c=>out+=c);
 let response;
 for(let n=0;n<60;n++){try{response=await req(17849,'/api/status');break;}catch{await delay(150);}}
 assert(response,'Launcher failed: '+out);
 assert.equal(response.status,200);assert.equal(JSON.parse(response.text).state,'model_missing');
 assert.equal((await req(17849,'/api/chat','POST',{messages:[{role:'user',content:'Hello'}]})).status,503);
 ready=true;assert.equal(JSON.parse((await req(17849,'/api/status')).text).state,'ready');
 const first=await req(17849,'/api/chat','POST',{messages:[{role:'user',content:'Hello'}]});
 assert.equal(first.status,200);const answer=JSON.parse(first.text).message;
 const second=await req(17849,'/api/chat','POST',{messages:[{role:'user',content:'Hello'},{role:'assistant',content:answer},{role:'user',content:'Remember my greeting?'}]});
 assert.equal(second.status,200);assert.match(JSON.parse(second.text).message,/Hello \| Remember my greeting/);
 assert.equal(seen[1].model,'qwen3:4b-instruct');assert.equal(seen[1].messages.length,4);assert.equal(seen[1].messages[2].content,answer);assert.equal(seen[1].stream,false);
 assert.equal((await req(17849,'/api/status','GET',null,{Origin:'https://attacker.example'})).status,403);
 assert.equal((await req(17849,'/api/status','GET',null,{Host:'attacker.example:17849'})).status,403);
 assert.equal((await req(17849,'/api/status','GET',null,{'X-Vanta-Client':''})).status,403);
 assert.equal((await req(17849,'/api/chat','OPTIONS')).status,405);
 assert.equal((await req(17849,'/api/chat','POST',{messages:[{role:'system',content:'no'}]})).status,400);
 assert.equal((await req(17849,'/../server.ps1')).status,404);
 const page=await req(17849,'/');assert.equal(page.status,200);assert.match(page.text,/How can I help/);assert.match(page.headers['content-security-policy'],/connect-src 'self'/);
 const script=await req(17849,'/app.js');assert.match(script.text,/content\.textContent=text/);assert(!script.text.includes('innerHTML'));
 await verifyClient(script.text,async messages=>{
  const result=await req(17849,'/api/chat','POST',{messages});assert.equal(result.status,200);return JSON.parse(result.text).message;
 });
 await new Promise(r=>fixture.close(r));
 assert.equal(JSON.parse((await req(17849,'/api/status')).text).state,'offline');
 const report={result:'PASS',runtime:'Windows built-in powershell.exe via Start Vanta.cmd',checks:['launcher starts local server','model missing status','model missing chat 503','ready status','chat API returns fixture answer','multi-turn preserves previous user and assistant messages','25 turns continue beyond 40 displayed messages with recent complete context','character budget removes oldest complete turns','double submit during model status issues one check','fixed qwen3:4b-instruct model','host rejection','cross-origin rejection','custom client header required','preflight denied','system role rejected','path traversal denied','static app served with restrictive CSP','model text uses textContent','Ollama offline status'],note:'Fixture verifies integration and request history; real Qwen3 inference and hardware performance require installed Ollama/model.',launcherOutput:out.trim()};
 console.log(JSON.stringify(report,null,2));
})().catch(e=>{console.error(e);process.exitCode=1;}).finally(()=>{
 fixture.close();
 if(child){
  try{execFileSync('taskkill',['/PID',String(child.pid),'/T','/F'],{windowsHide:true,timeout:2500,stdio:'ignore'});}catch{child.kill();}
  child.stdout.destroy();child.stderr.destroy();child.unref();
 }
});
