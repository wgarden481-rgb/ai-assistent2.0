'use strict';
const $ = id => document.getElementById(id);
let history = [], busy = false, modelReady = false;
const api = async (path, data) => {
  const response = await fetch(path, {method:data ? 'POST':'GET', headers:{'X-Vanta-Client':'1', ...(data ? {'Content-Type':'application/json'}:{})}, ...(data ? {body:JSON.stringify(data)}:{})});
  const value = await response.json();
  if (!response.ok) throw new Error(value.error || 'The local server could not complete this request.');
  return value;
};
function notice(text='') { $('notice').textContent=text; $('notice').hidden=!text; }
async function status(checkWhileSending=false) {
  if (busy && checkWhileSending!==true) return;
  $('status-label').textContent='Checking model';
  try {
    const value = await api('/api/status');
    modelReady=value.state==='ready';
    $('status').classList.toggle('ready',modelReady);
    $('status-label').textContent=modelReady ? 'Qwen3 4B · Ready' : value.state==='model_missing' ? 'Model needed' : 'Ollama offline';
    notice(modelReady ? '' : value.message + ' See README.txt for setup. Click the status above to check again.');
  } catch (error) { modelReady=false; $('status-label').textContent='Server disconnected'; notice('The VANTA server is unavailable. Keep the launcher window open and reload this page.'); }
}
function addMessage(role,text) {
  const article=document.createElement('article'); article.className='message '+role;
  const label=document.createElement('div'); label.className='who'; label.textContent=role==='user'?'YOU':'VANTA';
  const content=document.createElement('div'); content.className='text'; content.textContent=text;
  article.append(label,content); $('messages').append(article); return content;
}
function resize(){ $('input').style.height='auto'; $('input').style.height=Math.min($('input').scrollHeight,180)+'px'; }
function recentMessages(previous,prompt) {
  const next=[...previous,{role:'user',content:prompt}];
  while(next.length>40 || next.reduce((sum,message)=>sum+message.content.length,0)>64000){next.splice(0,2);}
  return next;
}
$('composer').addEventListener('submit',async event=>{
  event.preventDefault(); if(busy) return;
  const prompt=$('input').value.trim(); if(!prompt) return;
  busy=true; $('send').disabled=true; $('new').disabled=true; $('input').disabled=true;
  try {
    if(!modelReady){await status(true); if(!modelReady) return;}
    notice(); $('welcome').hidden=true;
    addMessage('user',prompt); $('input').value=''; resize();
    const answer=addMessage('assistant','Thinking on your computer…'); window.scrollTo({top:document.body.scrollHeight,behavior:'smooth'});
    const next=recentMessages(history,prompt);
    try { const result=await api('/api/chat',{messages:next}); answer.textContent=result.message; history=[...next,{role:'assistant',content:result.message.slice(0,16000)}]; }
    catch(error){answer.closest('article').remove(); const last=$('messages').lastElementChild; if(last)last.remove(); $('input').value=prompt; resize(); notice(error.message+' Your message is in the composer so you can retry.');}
  }
  finally{busy=false;$('send').disabled=false;$('new').disabled=false;$('input').disabled=false;$('input').focus();window.scrollTo({top:document.body.scrollHeight,behavior:'smooth'});}
});
$('input').addEventListener('input',resize);
$('input').addEventListener('keydown',event=>{if(event.key==='Enter'&&!event.shiftKey&&!event.isComposing){event.preventDefault();$('composer').requestSubmit();}});
$('new').addEventListener('click',()=>{if(busy)return;history=[];$('messages').replaceChildren();$('welcome').hidden=false;$('input').value='';resize();notice();status();$('input').focus();});
$('status').addEventListener('click',status);
document.querySelectorAll('[data-prompt]').forEach(button=>button.addEventListener('click',()=>{$('input').value=button.dataset.prompt;resize();$('input').focus();}));
status();
