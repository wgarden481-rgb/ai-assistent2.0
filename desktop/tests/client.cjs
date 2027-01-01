const vm=require('node:vm');
const assert=require('node:assert/strict');
async function verifyClient(script,reply=async()=> 'Fixture answer') {
 const nodes=new Map();
 const node=id=>{if(!nodes.has(id))nodes.set(id,{value:'',style:{},classList:{toggle(){}},listeners:{},addEventListener(type,handler){this.listeners[type]=handler;},focus(){}});return nodes.get(id);};
 const context=vm.createContext({document:{getElementById:node,querySelectorAll:()=>[],body:{scrollHeight:0}},window:{scrollTo(){}},fetch:async()=>({ok:true,json:async()=>({state:'ready'})})});
 vm.runInContext(script,context);await new Promise(r=>setTimeout(r,0));
 const recent=vm.runInContext('recentMessages',context);
 let rolling=[];
 for(let turn=1;turn<=25;turn++){
  const messages=recent(rolling,'Turn '+turn);
  assert(messages.length<=40);assert.equal(messages.length%2,1);assert.equal(messages[0].role,'user');
  const answer=await reply(messages);
  rolling=[...messages,{role:'assistant',content:answer.slice(0,16000)}];
 }
 assert.equal(rolling[0].content,'Turn 6');assert.equal(rolling[rolling.length-2].content,'Turn 25');
 const large=[];for(let turn=0;turn<3;turn++)large.push({role:'user',content:'u'.repeat(16000)},{role:'assistant',content:'a'.repeat(16000)});
 const trimmed=recent(large,'Latest question');assert.equal(trimmed.length,3);assert.equal(trimmed[2].content,'Latest question');
 await reply(trimmed);
 vm.runInContext('modelReady=false',context);node('input').value='Check first';
 let checking=0,finishCheck;
 context.fetch=()=>{checking++;return new Promise(resolve=>{finishCheck=()=>resolve({ok:true,json:async()=>({state:'offline',message:'fixture offline'})});});};
 const firstSubmit=node('composer').listeners.submit({preventDefault(){}});
 await node('composer').listeners.submit({preventDefault(){}});
 assert.equal(checking,1);assert.equal(node('send').disabled,true);
 finishCheck();await firstSubmit;assert.equal(node('send').disabled,false);
 return ['25 turns retain latest complete context','character budget drops oldest complete turns','double-submit guard covers pending model status'];
}
module.exports=verifyClient;
if(require.main===module){
 const fs=require('node:fs'),path=require('node:path');
 verifyClient(fs.readFileSync(path.join(__dirname,'../app/app.js'),'utf8')).then(checks=>console.log(JSON.stringify({result:'PASS',checks},null,2))).catch(error=>{console.error(error);process.exitCode=1;});
}
