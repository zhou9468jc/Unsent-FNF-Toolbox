import os
import sys
import json
import time
import uuid
import threading
import ctypes
import socket
import http.client
import tempfile
from urllib.parse import urlsplit
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

allow_monitor = False
HOST = "127.0.0.1"
PORT = 49152
BIND_HOST = HOST
LAN_MODE = False
BASE_DIR = os.path.dirname(os.path.realpath(__file__))
SETTINGS_FILE = os.path.join(BASE_DIR, "data", "settings.json")
LANGUAGE_FILE = os.path.join(BASE_DIR, "data", "language.json")
TEMP_DIR = os.path.join(tempfile.gettempdir(), "UTB_WebHelper")
os.makedirs(TEMP_DIR, exist_ok=True)

REQUEST_FILE = os.path.join(TEMP_DIR, "request.json")
RESULT_PREFIX = "result_"
HEALTH_PATH = "/__utb_health"
HEALTH_TOKEN = "UTB_WEBHELPER_V1"
STATUS_FILE = os.path.join(TEMP_DIR, "status.json")

request_lock = threading.Lock()
PARENT_PID = os.getppid()
SERVER_PID = os.getpid()

HTML = r"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="dark light">
<title>UTB Mod Settings</title>
<style>
:root{
 font-family:"Segoe UI","Microsoft YaHei",sans-serif;color-scheme:dark;
 --bg:#0d111b;--bg-glow1:#23365355;--bg-glow2:#27314b44;
 --panel:#171e2c;--panel2:#1d2636;--border:#2b374b;
 --text:#e8edf7;--muted:#8997ad;--blue:#6598ef;--blue2:#477bd2;
 --input:#101724;--input-border:#35445d;
 --button-secondary:#29364a;--button-secondary-border:#3a4a63;
 --button-secondary-hover:#364862;--danger:#743c49;--danger-border:#96505d;
 --danger-hover:#914b59;--output:#0d131e;--output-text:#a9c7ff;
 --section-title:#a9caff;--status:#a9c6f4;--address:#71819b;
 --modified:#25334a55;--unsaved-bg:#44351e55;--unsaved-border:#826b3b;
 --unsaved-text:#f0c477;--shadow:#0002;--sidebar-bg:#0d111bee;
 background:var(--bg);color:var(--text);
}
:root[data-theme="light"]{
 color-scheme:light;
 --bg:#edf1f7;--bg-glow1:#d8e6fa99;--bg-glow2:#e5ddf599;
 --panel:#fff;--panel2:#f5f7fb;--border:#d8dfeb;
 --text:#202b3c;--muted:#68778d;--blue:#3979d8;--blue2:#2868c5;
 --input:#fff;--input-border:#cbd5e3;
 --button-secondary:#e8edf5;--button-secondary-border:#cbd5e3;
 --button-secondary-hover:#dce5f1;--danger:#b94e5d;--danger-border:#a84252;
 --danger-hover:#a53e4e;--output:#f3f6fb;--output-text:#315d9e;
 --section-title:#315f9e;--status:#315f9e;--address:#77869b;
 --modified:#e8f1ff;--unsaved-bg:#fff5dc;--unsaved-border:#e4c77e;
 --unsaved-text:#805b12;--shadow:#1b2c4510;--sidebar-bg:#edf1f7ee;
}
*{box-sizing:border-box}
body{
 margin:0;min-height:100vh;color:var(--text);
 background:radial-gradient(ellipse at 15% 0%,var(--bg-glow1),transparent 38%),
 radial-gradient(ellipse at 100% 30%,var(--bg-glow2),transparent 35%),var(--bg);
 transition:background .2s,color .2s;
}
button,input,select{font:inherit}
button{
 border:1px solid transparent;border-radius:9px;padding:10px 14px;
 background:var(--blue2);color:#fff;font-weight:650;cursor:pointer;
 transition:background .15s,border-color .15s,transform .15s;
}
button:hover:not(:disabled){background:var(--blue)}
button:active:not(:disabled){transform:scale(.98)}
button:disabled{opacity:.4;cursor:not-allowed}
button.secondary{background:var(--button-secondary);border-color:var(--button-secondary-border);color:var(--text)}
button.secondary:hover:not(:disabled){background:var(--button-secondary-hover)}
button.danger{background:var(--danger);border-color:var(--danger-border)}
button.danger:hover:not(:disabled){background:var(--danger-hover)}
button.small{padding:8px 10px;font-size:12px;white-space:nowrap}
input,select{
 width:100%;min-width:0;padding:10px 12px;border:1px solid var(--input-border);
 border-radius:9px;background:var(--input);color:var(--text);outline:none;
}
input:focus,select:focus{border-color:var(--blue);box-shadow:0 0 0 3px #6598ef22}
input:disabled,select:disabled{opacity:.5;cursor:not-allowed}
header{padding:25px 30px 18px;max-width:1500px;margin:auto}
.header-top{display:flex;align-items:center;justify-content:space-between;gap:12px}
.header-title{display:flex;align-items:center;gap:13px;min-width:0}
.logo{
 width:42px;height:42px;flex-shrink:0;display:grid;place-items:center;border-radius:12px;
 background:linear-gradient(145deg,#578fe8,#344f88);font-size:19px;
 font-weight:800;box-shadow:0 5px 18px #477bd244;color:#fff;
}
h1{font-size:23px;margin:0}
#subtitle{font-size:12px;color:var(--muted);margin-top:5px}
#themeToggle{flex-shrink:0;display:flex;align-items:center;gap:7px;padding:9px 12px;font-size:12px}
#status{font-size:13px;color:var(--status);margin-top:13px}
#serverAddress{font-size:11px;color:var(--address);margin-top:5px;overflow-wrap:anywhere}
#unsaved{
 display:none;margin-top:12px;padding:9px 12px;border:1px solid var(--unsaved-border);
 border-radius:9px;background:var(--unsaved-bg);color:var(--unsaved-text);font-size:12px;
}
.layout{
 max-width:1500px;margin:auto;padding:0 30px 35px;
 display:grid;grid-template-columns:minmax(0,1fr) 310px;gap:20px;align-items:start;
}
.settings-panel{min-width:0}
.section{
 background:linear-gradient(145deg,var(--panel),var(--panel2));border:1px solid var(--border);
 border-radius:14px;padding:17px 19px;margin-bottom:13px;box-shadow:0 8px 24px var(--shadow);
}
.section-title{display:flex;align-items:center;gap:9px;color:var(--section-title);font-size:15px;font-weight:750;margin-bottom:5px}
.section-title:before{content:"";width:3px;height:16px;border-radius:5px;background:var(--blue)}
.section-desc{color:var(--muted);font-size:12px;margin-bottom:12px}
.setting{
 display:grid;grid-template-columns:minmax(150px,1fr) minmax(220px,1.1fr);
 align-items:center;gap:18px;padding:14px 0;border-top:1px solid var(--border);
}
.setting.modified{margin:0 -8px;padding-left:8px;padding-right:8px;background:var(--modified);border-radius:8px}
.name{font-size:13px;font-weight:650}
.desc{color:var(--muted);font-size:11px;line-height:1.55;margin-top:5px;white-space:pre-line}
.control{display:flex;align-items:center;justify-content:flex-end;gap:7px;min-width:0;flex-wrap:wrap}
.control input:not([type=checkbox]),.control select{flex:1}

/* Toggle 开关 */
.toggle{position:relative;display:inline-flex;width:46px;height:25px;flex-shrink:0}
.toggle input{position:absolute;opacity:0;width:0;height:0}
.toggle-track{
 position:absolute;inset:0;border-radius:20px;background:var(--button-secondary);
 border:1px solid var(--input-border);cursor:pointer;transition:background .2s,border-color .2s;
}
.toggle-track:before{
 content:"";position:absolute;width:17px;height:17px;left:3px;top:3px;
 border-radius:50%;background:var(--muted);transition:transform .2s,background .2s;
 box-shadow:0 1px 3px #0003;
}
.toggle input:checked+.toggle-track{background:var(--blue2);border-color:var(--blue)}
.toggle input:checked+.toggle-track:before{transform:translateX(21px);background:#fff}
.toggle input:focus-visible+.toggle-track{outline:3px solid #6598ef55;outline-offset:3px}
.toggle input:disabled+.toggle-track{opacity:.5;cursor:not-allowed}

/* 数值输入框与滑块 */
.number-control{display:flex;align-items:center;gap:10px;width:100%;min-width:0}
.number-control .value-input{width:100px;flex:0 0 100px}
.number-control input[type=range]{
 flex:1;min-width:65px;width:auto;height:6px;padding:0;border:0;
 border-radius:10px;background:var(--button-secondary);accent-color:var(--blue);
 cursor:pointer;box-shadow:none;
}
.number-control input[type=range]:focus{box-shadow:0 0 0 3px #6598ef22}
.number-control input[type=range]:disabled{opacity:.45;cursor:not-allowed}
.number-unit{font-size:12px;color:var(--muted);min-width:13px}

.sidebar{position:sticky;top:16px;display:flex;flex-direction:column;gap:13px}
.side-card{
 background:linear-gradient(145deg,var(--panel),var(--panel2));border:1px solid var(--border);
 border-radius:14px;padding:16px;box-shadow:0 8px 24px var(--shadow);
}
.side-title{font-size:14px;font-weight:750;margin-bottom:13px}
.action-list{display:grid;grid-template-columns:1fr;gap:9px}
.action-list button{width:100%;text-align:center}
.action-divider{height:1px;background:var(--border);margin:3px 0}
.output-header{display:flex;align-items:center;justify-content:space-between;gap:10px}
.output-header .side-title{margin-bottom:13px}
.output-close{display:none;width:30px;height:30px;padding:0;font-size:21px;line-height:1}
#outputBox{border:1px solid var(--border);border-radius:10px;overflow:hidden;transition:border-color .2s,box-shadow .2s}
#outputBox.error{border-color:#db6673;box-shadow:0 0 0 2px #db667322}
#outputBox.success{border-color:#55a88a;box-shadow:0 0 0 2px #55a88a22}
#output{
 min-height:90px;max-height:360px;overflow:auto;margin:0;padding:13px;
 background:var(--output);color:var(--output-text);white-space:pre-wrap;overflow-wrap:anywhere;
 font:12px/1.6 Consolas,monospace;scroll-margin-top:20px;
}
.output-label{color:var(--muted);font-size:11px;margin-bottom:8px}
@media(max-width:1050px){
 .layout{grid-template-columns:minmax(0,1fr) 270px}
 .setting{grid-template-columns:1fr}
 .control{justify-content:flex-start}
}
@media(max-width:760px){
 header{padding:17px 14px 13px}
 h1{font-size:19px}
 .logo{width:38px;height:38px}
 #themeToggle{padding:8px 10px;font-size:11px}
 .layout{display:flex;flex-direction:column;padding:0 12px 25px;gap:13px}
 .sidebar{
  position:sticky;top:0;z-index:20;width:100%;order:-1;gap:0;padding:5px 0;
  background:var(--sidebar-bg);backdrop-filter:blur(14px);
 }
 .side-card{padding:12px;border-radius:12px}
 .action-list{grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}
 .action-list button{padding:10px 6px;font-size:12px}
 .action-divider{display:none}
 .side-title{margin-bottom:9px}
 .output-card{display:none}
 .output-header .side-title{margin-bottom:0}
 .output-close{display:block;flex-shrink:0}
 .settings-panel{width:100%}
 .section{padding:14px}
 .setting{grid-template-columns:minmax(0,1fr);gap:10px}
 .control{justify-content:flex-start}
}
@media(max-width:390px){
 .control{gap:5px}
 .control button{flex:1}
 .action-list button{font-size:11px}
 #themeToggle{padding:7px 8px}
 .number-control{gap:6px}
 .number-control .value-input{width:75px;flex-basis:75px}
}
</style>
</head>
<body>
<header>
 <div class="header-top">
  <div class="header-title">
   <div class="logo">U</div>
   <div>
    <h1 id="heading">UTB Mod Settings</h1>
    <div id="subtitle">Loading settings...</div>
   </div>
  </div>
  <button id="themeToggle" class="secondary" type="button">
   <span id="themeIcon">◐</span><span id="themeText">Follow System</span>
  </button>
 </div>
 <div id="status"></div>
 <div id="serverAddress"></div>
 <div id="unsaved"></div>
</header>
<div class="layout">
 <section class="settings-panel" id="settings"></section>
 <aside class="sidebar">
  <div class="side-card">
   <div class="side-title" id="actionTitle">Settings Actions</div>
   <div class="action-list">
    <button id="saveAll" type="button">Save Settings</button>
    <button id="refresh" class="secondary" type="button">Refresh settings</button>
    <div class="action-divider"></div>
    <button id="undoAll" class="secondary" type="button">Undo All</button>
    <button id="defaultAll" class="danger" type="button">Restore All Defaults</button>
   </div>
  </div>
  <div class="side-card output-card" id="outputCard">
   <div class="output-header">
    <div class="side-title" id="outputHeading">Output</div>
    <button type="button" id="closeOutput" class="secondary small output-close" aria-label="Close operation output">×</button>
   </div>
   <div class="output-label" id="outputTitle">Operation information and error logs</div>
   <div id="outputBox"><pre id="output">Waiting for operations...</pre></div>
  </div>
 </aside>
</div>
<script>
const $=id=>document.getElementById(id);
let entries=[],lang="English",languages={},original={},defaults={},pending={},busy=false;
const themeQuery=window.matchMedia("(prefers-color-scheme: dark)");
let themeMode=localStorage.getItem("utb_theme_mode")||"system";
if(!["system","dark","light"].includes(themeMode))themeMode="system";

const translationKeys={
 title:"Web_Title",sub:"Web_Subtitle",refresh:"Web_Refresh",
 output:"Web_Output",outputInfo:"Web_OutputInfo",actions:"Web_Actions",
 waiting:"Web_Waiting",loading:"Web_Loading",saved:"Web_Saved",
 save:"Web_SaveAll",saving:"Web_Saving",failed:"Web_Failed",
 enabled:"Web_Enabled",disabled:"Web_Disabled",empty:"Web_Empty",
 loadError:"Web_LoadError",invalidInteger:"Web_InvalidInteger",
 invalidNumber:"Web_InvalidNumber",applyError:"Web_ApplyError",
 undoAll:"Web_UndoAll",undo:"Web_Undo",unsaved:"Web_Unsaved",
 nothing:"Web_NothingToSave",confirmRefresh:"Web_DiscardConfirm",
 confirmUndo:"Web_ConfirmUndo",default:"Web_Default",
 defaultAll:"Web_DefaultAll",confirmDefault:"Web_ConfirmDefault",
 defaultDone:"Web_DefaultDone",defaultOneDone:"Web_DefaultOneDone",
 noDefault:"Web_NoDefault",saveDone:"Web_SaveDone",
 closeOutput:"Web_CloseOutput",themeSystem:"Web_ThemeSystem",
 themeDark:"Web_ThemeDark",themeLight:"Web_ThemeLight",
 themeTitle:"Web_ThemeTitle",themeSystemStatus:"Web_ThemeSystemStatus",
 themeDarkStatus:"Web_ThemeDarkStatus",themeLightStatus:"Web_ThemeLightStatus",
 undoDone:"Web_UndoDone"
};

const fallbackWords={
 title:"UTB Mod Settings",
 sub:"Settings are read from the mod definition file and current game save.",
 refresh:"Refresh settings",output:"Output",outputInfo:"Operation information and error logs",
 actions:"Settings Actions",waiting:"Waiting for operations...",
 loading:"Loading settings...",saved:"Settings loaded",
 save:"Save Settings",saving:"Applying...",failed:"Operation failed",
 enabled:"Enabled",disabled:"Disabled",empty:"No settings found.",
 loadError:"Could not load settings. Make sure the game is running.",
 invalidInteger:"Please enter a valid integer: ",
 invalidNumber:"Please enter a valid number: ",
 applyError:"Failed to apply settings: ",
 undoAll:"Undo All",undo:"Undo",unsaved:"{1} changes pending",
 nothing:"There are no changes to save.",
 confirmUndo:"Discard all unsaved changes and restore the last saved values?",
 confirmRefresh:"You have unsaved changes. Discard them and reload?",
 default:"Restore Default",defaultAll:"Restore All Defaults",
 confirmDefault:"Restore every setting to its default value? Changes will not be saved until you click Save.",
 defaultDone:"All settings have been restored to their default values. Remember to save.",
 defaultOneDone:"This setting has been restored to its default value.",
 noDefault:"No default value is defined for this setting.",
 saveDone:"All changes have been saved.",
 closeOutput:"Close operation output",
 themeSystem:"Follow System",themeDark:"Dark Mode",themeLight:"Light Mode",
 themeTitle:"Switch Theme",
 themeSystemStatus:"Currently following system theme",
 themeDarkStatus:"Currently using dark mode",
 themeLightStatus:"Currently using light mode",
 undoDone:"All unsaved changes have been discarded."
};

function tr(k){
 const key=translationKeys[k],current=languages[lang],english=languages.English;
 if(key&&current&&current[key]!==undefined)return String(current[key]);
 if(key&&english&&english[key]!==undefined)return String(english[key]);
 return fallbackWords[k]??k;
}
function esc(s){
 return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
}
function clone(v){return JSON.parse(JSON.stringify(v))}
function equal(a,b){return JSON.stringify(a)===JSON.stringify(b)}
function has(o,k){return Object.prototype.hasOwnProperty.call(o,k)}

async function api(url,body){
 const r=await fetch(url,body?{
  method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(body)
 }:{});
 let d;
 try{d=await r.json()}catch(e){throw new Error(tr("failed")+" (HTTP "+r.status+")")}
 if(!r.ok)throw new Error(d.message||r.statusText||("HTTP "+r.status));
 return d;
}

function applyTheme(){
 const dark=themeMode==="dark"||(themeMode==="system"&&themeQuery.matches);
 document.documentElement.dataset.theme=dark?"dark":"light";
 $("themeIcon").textContent=themeMode==="system"?"◐":dark?"☾":"☀";
 $("themeText").textContent=tr(themeMode==="system"?"themeSystem":dark?"themeDark":"themeLight");
 $("themeToggle").title=tr(themeMode==="system"?"themeSystemStatus":dark?"themeDarkStatus":"themeLightStatus");
 $("themeToggle").setAttribute("aria-label",tr("themeTitle"));
}
function cycleTheme(){
 themeMode=themeMode==="system"?"dark":themeMode==="dark"?"light":"system";
 localStorage.setItem("utb_theme_mode",themeMode);
 applyTheme();
}
$("themeToggle").addEventListener("click",cycleTheme);
if(themeQuery.addEventListener)themeQuery.addEventListener("change",()=>{if(themeMode==="system")applyTheme()});
else if(themeQuery.addListener)themeQuery.addListener(()=>{if(themeMode==="system")applyTheme()});
applyTheme();

function showOutput(message,type){
 $("output").textContent=String(message);
 $("outputBox").className=type||"";
 $("outputCard").style.display="block";
 if(type==="error"){
  $("outputCard").scrollIntoView({behavior:"smooth",block:"end"});
  window.scrollTo({top:document.documentElement.scrollHeight,behavior:"smooth"});
 }
}

/* percent 的网页数值是 0～100，游戏存档仍是 0～1 */
function toDisplayValue(item,value){
 return String(item.type||"").toLowerCase()==="percent"?Number(value)*100:value;
}
function toStoredValue(item,value){
 return String(item.type||"").toLowerCase()==="percent"?Number(value)/100:value;
}

function getValue(item,row){
 const type=String(item.type||"string").toLowerCase();
 const control=row.querySelector(".value-input,select,input[type=checkbox]");
 let value=type==="bool"?control.checked:control.value;
 if(["int","integer"].includes(type)){
  value=Number(value);
  if(!Number.isInteger(value))throw new Error(tr("invalidInteger")+item.save);
 }else if(["float","percent","number"].includes(type)){
  value=Number(value);
  if(!Number.isFinite(value))throw new Error(tr("invalidNumber")+item.save);
  if(type==="percent")value/=100;
 }
 return value;
}

function makeControl(item,value){
 const type=String(item.type||"string").toLowerCase();
 const id="v_"+item.save;

 if(type==="bool"){
  return `<label class="toggle">
   <input id="${esc(id)}" type="checkbox" ${value?"checked":""}>
   <span class="toggle-track"></span>
  </label>`;
 }

 if(Array.isArray(item.options)&&item.options.length&&!(item.options.length===1&&item.options[0]===" ")){
  return `<select id="${esc(id)}">${item.options.map(v=>`<option value="${esc(v)}" ${String(v)===String(value)?"selected":""}>${esc(v)}</option>`).join("")}</select>`;
 }

 const numeric=["int","integer","float","percent","number"].includes(type);
 if(!numeric)return `<input id="${esc(id)}" class="value-input" type="text" value="${esc(value??"")}">`;

 const percent=type==="percent";
 const scale=percent?100:1;
 const min=item.min!==undefined?Number(item.min)*scale:0;
 const max=item.max!==undefined?Number(item.max)*scale:(percent?100:100);
 const step=item.step!==undefined?Number(item.step)*scale:(["int","integer"].includes(type)?1:percent?1:0.01);
 const current=Number(value??0)*scale;
 const validRange=Number.isFinite(min)&&Number.isFinite(max)&&max>min;
 const validStep=Number.isFinite(step)&&step>0?step:1;
 const slider=validRange?`
  <input class="range-input" type="range"
   min="${esc(min)}" max="${esc(max)}" step="${esc(validStep)}"
   value="${esc(Math.min(max,Math.max(min,current)))}"
   aria-label="${esc(item.name||item.save)}">`:"";

 return `<div class="number-control">
  <input id="${esc(id)}" class="value-input" type="number"
   value="${esc(current)}"
   ${validRange?`min="${esc(min)}" max="${esc(max)}"`:""}
   step="${esc(validStep)}">
  ${slider}
  ${percent?'<span class="number-unit">%</span>':""}
 </div>`;
}

function findRow(key){
 return [...document.querySelectorAll(".setting")].find(r=>{
  const c=r.querySelector("input,select");
  return c&&c.id==="v_"+key;
 });
}
function updateRow(item,row){
 const key=String(item.save);
 const modified=has(pending,key);
 row.classList.toggle("modified",modified);
 row.querySelector(".undo-one").disabled=busy||!modified;
 row.querySelector(".default-one").disabled=busy||!has(defaults,key);
 row.querySelectorAll("input,select").forEach(control=>control.disabled=busy);
}
function updateUnsaved(){
 const count=Object.keys(pending).length;
 $("unsaved").style.display=count?"block":"none";
 $("unsaved").textContent=count?tr("unsaved").replace("{1}",count):"";
 $("saveAll").disabled=busy||count===0;
 $("undoAll").disabled=busy||count===0;
 $("defaultAll").disabled=busy;
 $("refresh").disabled=busy;
 for(const item of entries){
  const row=findRow(String(item.save||""));
  if(row)updateRow(item,row);
 }
}
function markChanged(item,row){
 const key=String(item.save);
 try{
  const value=getValue(item,row);
  if(equal(value,original[key]))delete pending[key];
  else pending[key]=value;
  updateRow(item,row);
  updateUnsaved();
 }catch(e){showOutput(e.message,"error")}
}
function setControlValue(row,value){
 const control=row.querySelector(".value-input,select,input[type=checkbox]");
 if(!control)return;
 if(control.type==="checkbox"){
  control.checked=!!value;
  return;
 }
 const item=entries.find(x=>"v_"+x.save===control.id);
 const display=item?toDisplayValue(item,value):value;
 control.value=display??"";
 const slider=row.querySelector(".range-input");
 if(slider)slider.value=display??0;
}
function undoOne(item,row){
 const key=String(item.save);
 if(!has(pending,key))return;
 setControlValue(row,original[key]);
 delete pending[key];
 updateRow(item,row);
 updateUnsaved();
 showOutput((item.name||key)+": "+tr("undo"),"success");
}
function defaultOne(item,row){
 const key=String(item.save);
 if(!has(defaults,key)){
  showOutput((item.name||key)+": "+tr("noDefault"),"error");
  return;
 }
 setControlValue(row,defaults[key]);
 markChanged(item,row);
 showOutput((item.name||key)+": "+tr("defaultOneDone"),"success");
}
function render(data){
 entries=data.entries||[];
 languages=data.languages||{};
 lang=data.language&&data.language!=="###GloBal_Language"&&
 languages[data.language]&&typeof languages[data.language]==="object"
 ?data.language:"English";
 if(!languages.English||typeof languages.English!=="object")
  throw new Error("language.json is missing English");

 document.documentElement.lang=lang==="Chinese"?"zh-CN":"en";
 original=clone(data.values||{});
 defaults={};pending={};

 $("heading").textContent=tr("title");
 document.title=tr("title");
 $("subtitle").textContent=tr("sub");
 $("refresh").textContent=tr("refresh");
 $("actionTitle").textContent=tr("actions");
 $("outputHeading").textContent=tr("output");
 $("outputTitle").textContent=tr("outputInfo");
 $("output").textContent=tr("waiting");
 $("closeOutput").setAttribute("aria-label",tr("closeOutput"));
 $("saveAll").textContent=tr("save");
 $("undoAll").textContent=tr("undoAll");
 $("defaultAll").textContent=tr("defaultAll");
 applyTheme();

 for(const item of entries){
  const key=String(item.save||"");
  if(!key||key.toLowerCase().startsWith("title"))continue;
  if(has(item,"value"))defaults[key]=clone(item.value);
 }
 const root=$("settings");
 root.innerHTML="";
 let section=null;
 for(const item of entries){
  const key=String(item.save||"");
  if(!key)continue;
  if(key.toLowerCase().startsWith("title")){
   section=document.createElement("section");
   section.className="section";
   section.innerHTML=
    `<div class="section-title">${esc(item.name||key)}</div>`+
    `<div class="section-desc">${esc(item.description_chinese&&lang==="Chinese"?item.description_chinese:item.description_english&&lang==="English"?item.description_english:item.description||"")}</div>`;
   root.appendChild(section);
   continue;
  }
  if(!section){
   section=document.createElement("section");
   section.className="section";
   root.appendChild(section);
  }
  const value=has(original,key)?original[key]:item.value;
  original[key]=clone(value);
  const desc=lang==="Chinese"?(item.description_chinese||item.description||""):(item.description_english||item.description||"");
  const row=document.createElement("div");
  row.className="setting";
  row.innerHTML=
   `<div><div class="name">${esc(item.name||key)}</div><div class="desc">${esc(desc)}</div></div>`+
   `<div class="control">${makeControl(item,value)}`+
   `<button type="button" class="secondary small undo-one" disabled>${esc(tr("undo"))}</button>`+
   `<button type="button" class="danger small default-one" ${has(defaults,key)?"":"disabled"}>${esc(tr("default"))}</button></div>`;
  section.appendChild(row);

  const control=row.querySelector(".value-input,select,input[type=checkbox]");
  const slider=row.querySelector(".range-input");

  control.addEventListener("input",()=>{
   if(slider)slider.value=control.value;
   markChanged(item,row);
  });
  control.addEventListener("change",()=>markChanged(item,row));

  if(slider){
   slider.addEventListener("input",()=>{
    control.value=slider.value;
    markChanged(item,row);
   });
   slider.addEventListener("change",()=>{
    control.value=slider.value;
    markChanged(item,row);
   });
  }
  row.querySelector(".undo-one").addEventListener("click",()=>undoOne(item,row));
  row.querySelector(".default-one").addEventListener("click",()=>defaultOne(item,row));
 }
 if(!entries.length)root.textContent=tr("empty");
 updateUnsaved();
}
async function loadServerInfo(){
 try{
  const d=await api("/api/server-info");
  $("serverAddress").textContent=(d.lan?"LAN: ":"Local: ")+d.urls.join("  |  ");
 }catch(e){$("serverAddress").textContent=""}
}
async function load(force=false,internal=false){
 if(busy&&!internal)return;
 if(Object.keys(pending).length&&!force){
  if(!confirm(tr("confirmRefresh")))return;
 }
 $("status").textContent=tr("loading");
 try{
  const d=await api("/api/settings");
  render(d);
  await loadServerInfo();
  $("status").textContent=tr("saved");
 }catch(e){
  $("status").textContent=tr("loadError")+" "+e.message;
  showOutput(e.message,"error");
 }
}
async function saveAll(){
 if(busy)return;
 if(!Object.keys(pending).length){
  showOutput(tr("nothing"));
  return;
 }
 const changes=[];
 for(const item of entries){
  const key=String(item.save||"");
  if(!has(pending,key))continue;
  const row=findRow(key);
  if(!row)continue;
  try{
   changes.push({key,value:getValue(item,row),type:String(item.type||"string").toLowerCase()});
  }catch(e){
   showOutput(e.message,"error");
   return;
  }
 }
 if(!changes.length)return;
 busy=true;
 $("status").textContent=tr("saving");
 $("saveAll").textContent=tr("saving");
 updateUnsaved();
 let failure="";
 try{
  const result=await api("/api/apply-batch",{changes});
  if(!result.success){
   failure=result.message||tr("failed");
   showOutput(JSON.stringify(result,null,2),"error");
  }else{
   showOutput(JSON.stringify(result,null,2),"success");
  }
  await load(true,true);
  if(failure){
   $("status").textContent=tr("failed")+": "+failure;
   showOutput(JSON.stringify(result,null,2),"error");
  }else{
   $("status").textContent=tr("saveDone");
  }
 }catch(e){
  failure=e.message;
  $("status").textContent=tr("failed")+": "+failure;
  showOutput(tr("failed")+": "+failure,"error");
  await load(true,true);
  $("status").textContent=tr("failed")+": "+failure;
  showOutput(tr("failed")+": "+failure,"error");
 }finally{
  busy=false;
  $("saveAll").textContent=tr("save");
  updateUnsaved();
 }
}
function undoAll(){
 if(busy||!Object.keys(pending).length)return;
 if(!confirm(tr("confirmUndo")))return;
 for(const item of entries){
  const key=String(item.save||"");
  if(!has(pending,key))continue;
  const row=findRow(key);
  if(row){
   setControlValue(row,original[key]);
   delete pending[key];
   updateRow(item,row);
  }
 }
 updateUnsaved();
 showOutput(tr("undoDone"),"success");
}
function defaultAll(){
 if(busy)return;
 if(!Object.keys(defaults).length){
  showOutput(tr("noDefault"),"error");
  return;
 }
 if(!confirm(tr("confirmDefault")))return;
 for(const item of entries){
  const key=String(item.save||"");
  if(!has(defaults,key))continue;
  const row=findRow(key);
  if(row){
   setControlValue(row,defaults[key]);
   markChanged(item,row);
  }
 }
 updateUnsaved();
 showOutput(tr("defaultDone"),"success");
}
$("refresh").addEventListener("click",()=>load(false));
$("saveAll").addEventListener("click",saveAll);
$("undoAll").addEventListener("click",undoAll);
$("defaultAll").addEventListener("click",defaultAll);
$("closeOutput").addEventListener("click",()=>{
 $("outputCard").style.display="none";
});
load();
</script>
</body>
</html>"""

def get_lan_ip():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("192.0.2.1", 80))
        return sock.getsockname()[0]
    except OSError:
        try:
            for item in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
                ip = item[4][0]
                if not ip.startswith("127."):
                    return ip
        except OSError:
            pass
    finally:
        sock.close()
    return "未知"

def make_url(host):
    return "http://%s:%d/" % (host, PORT)

def get_access_urls():
    if not LAN_MODE:
        return ["http://127.0.0.1:%d/" % PORT]
    return [make_url("127.0.0.1"), make_url(get_lan_ip())]

def write_status(state, error=""):
    ip = get_lan_ip() if LAN_MODE else "127.0.0.1"
    data = {
        "state": state, "host": BIND_HOST, "port": PORT,
        "pid": SERVER_PID, "lan": LAN_MODE, "ip": ip,
        "url": make_url(ip), "error": str(error)
    }
    temp = STATUS_FILE + ".tmp"
    try:
        with open(temp, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False)
        os.replace(temp, STATUS_FILE)
    except OSError as exc:
        print("[UTB HTTP] Status write failed:", exc, flush=True)

def cleanup_ipc_files():
    try:
        for name in os.listdir(TEMP_DIR):
            if (name in ("request.json", "status.json", "status.json.tmp")
                or name.startswith("request.json.")
                or name.startswith("result_")):
                path = os.path.join(TEMP_DIR, name)
                if os.path.isfile(path):
                    try:
                        os.remove(path)
                    except OSError as e:
                        print("[UTB IPC] Cleanup failed:", name, e, flush=True)
    except OSError as e:
        print("[UTB IPC] Cleanup failed:", e, flush=True)

def load_definitions():
    with open(SETTINGS_FILE, "r", encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, list):
        raise ValueError("settings.json 根节点必须是数组")
    return [x for x in data if isinstance(x, dict) and x.get("save")]

def load_languages():
    with open(LANGUAGE_FILE, "r", encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError("language.json 根节点必须是对象")
    if not isinstance(data.get("English"), dict):
        raise ValueError("language.json 缺少 English 语言")
    return data

def game_request(payload, timeout=15):
    request_id = uuid.uuid4().hex
    request = dict(payload, id=request_id)
    result_file = os.path.join(TEMP_DIR, RESULT_PREFIX + request_id + ".json")

    with request_lock:
        try:
            if os.path.exists(REQUEST_FILE):
                try:
                    age = time.time() - os.path.getmtime(REQUEST_FILE)
                    if age > timeout + 15:
                        os.remove(REQUEST_FILE)
                    else:
                        raise RuntimeError("已有设置请求等待游戏处理")
                except FileNotFoundError:
                    pass

            temp = REQUEST_FILE + "." + request_id + ".tmp"
            with open(temp, "w", encoding="utf-8") as f:
                json.dump(request, f, ensure_ascii=False)
            os.replace(temp, REQUEST_FILE)

            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                if os.path.exists(result_file):
                    with open(result_file, "r", encoding="utf-8") as f:
                        result = json.load(f)
                    if not result.get("success"):
                        raise RuntimeError(result.get("message", "游戏处理失败"))
                    return result
                time.sleep(0.1)

            raise TimeoutError("等待游戏处理超时，请确认游戏仍在运行")
        except Exception as e:
            log_path = os.path.join(BASE_DIR, "web_server_error.log")
            try:
                with open(log_path, "a", encoding="utf-8") as f:
                    f.write("\n[%s] IPC %s: %s\n" % (
                        time.strftime("%Y-%m-%d %H:%M:%S"), request_id, str(e)
                    ))
            except Exception:
                pass
            raise
        finally:
            for path in (result_file, REQUEST_FILE + "." + request_id + ".tmp"):
                try:
                    if os.path.exists(path):
                        os.remove(path)
                except OSError:
                    pass
            try:
                if os.path.exists(REQUEST_FILE):
                    with open(REQUEST_FILE, "r", encoding="utf-8") as f:
                        pending_request = json.load(f)
                    if pending_request.get("id") == request_id:
                        os.remove(REQUEST_FILE)
            except Exception:
                pass

def check_existing_server():
    conn = None
    try:
        conn = http.client.HTTPConnection(HOST, PORT, timeout=2)
        conn.request("GET", HEALTH_PATH)
        response = conn.getresponse()
        healthy = response.status == 200 and response.read() == HEALTH_TOKEN.encode()
        if not healthy:
            return "occupied", None
        conn.request("GET", "/api/server-info")
        response = conn.getresponse()
        if response.status != 200:
            return "occupied", None
        info = json.loads(response.read().decode("utf-8"))
        return "existing", info
    except (ConnectionRefusedError, socket.timeout):
        return "free", None
    except OSError:
        return "free", None
    except Exception:
        return "occupied", None
    finally:
        if conn:
            conn.close()

class Handler(BaseHTTPRequestHandler):
    def send_json(self, status, data):
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def read_body(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except (TypeError, ValueError):
            raise ValueError("请求长度无效")
        if length <= 0 or length > 65536:
            raise ValueError("请求长度无效")
        raw = self.rfile.read(length)
        if len(raw) != length:
            raise ValueError("请求数据不完整")
        data = json.loads(raw.decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("请求数据格式无效")
        return data

    def do_GET(self):
        path = urlsplit(self.path).path

        if path == HEALTH_PATH:
            body = HEALTH_TOKEN.encode()
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return

        if path == "/api/server-info":
            self.send_json(200, {
                "success": True, "host": BIND_HOST, "port": PORT,
                "pid": SERVER_PID, "lan": LAN_MODE,
                "ip": get_lan_ip() if LAN_MODE else "127.0.0.1",
                "urls": get_access_urls()
            })
            return

        if path == "/":
            body = HTML.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)
            return

        if path == "/api/settings":
            try:
                definitions = load_definitions()
                languages = load_languages()
                result = game_request({"op": "read"})
                values = result.get("values", {})
                language = values.get("language", "English")

                if (language not in languages or language == "###GloBal_Language"
                    or not isinstance(languages.get(language), dict)):
                    language = "English"

                self.send_json(200, {
                    "success": True,
                    "entries": definitions,
                    "values": values,
                    "language": language,
                    "languages": languages
                })
            except Exception as e:
                self.send_json(503, {"success": False, "message": str(e)})
            return

        self.send_error(404)

    def do_POST(self):
        path = urlsplit(self.path).path
        if path not in ("/api/apply", "/api/apply-batch"):
            self.send_error(404)
            return

        try:
            data = self.read_body()

            if path == "/api/apply":
                key = str(data.get("key", "")).strip()
                value_type = str(data.get("type", "string")).lower()
                if not key:
                    raise ValueError("设置项名称不能为空")
                if key.lower().startswith("title"):
                    raise ValueError("标题项不能修改")
                if value_type not in ("string", "bool", "int", "integer", "float", "percent", "number"):
                    raise ValueError("不支持的类型")
                result = game_request({
                    "op": "apply", "key": key,
                    "value": data.get("value"), "type": value_type
                })
                self.send_json(200, result)
                return

            changes = data.get("changes")
            if not isinstance(changes, list) or not changes:
                raise ValueError("没有需要保存的修改")
            if len(changes) > 200:
                raise ValueError("一次最多保存 200 项")

            allowed = ("string", "bool", "int", "integer", "float", "percent", "number")
            applied = []

            for item in changes:
                if not isinstance(item, dict):
                    self.send_json(200, {
                        "success": False, "message": "修改数据格式无效",
                        "applied": applied, "failed_key": ""
                    })
                    return
                key = str(item.get("key", "")).strip()
                value_type = str(item.get("type", "string")).lower()

                if not key or key.lower().startswith("title"):
                    self.send_json(200, {
                        "success": False, "message": "无效的设置项名称",
                        "applied": applied, "failed_key": key
                    })
                    return
                if value_type not in allowed:
                    self.send_json(200, {
                        "success": False,
                        "message": "不支持的设置类型: " + value_type,
                        "applied": applied, "failed_key": key
                    })
                    return

                try:
                    result = game_request({
                        "op": "apply", "key": key,
                        "value": item.get("value"), "type": value_type
                    })
                    applied.append({"key": key, "result": result})
                except Exception as e:
                    self.send_json(200, {
                        "success": False,
                        "message": "保存项目 %s 时失败：%s" % (key, str(e)),
                        "applied": applied,
                        "failed_key": key
                    })
                    return

            self.send_json(200, {
                "success": True,
                "message": "所有修改均已保存",
                "applied": applied
            })
        except Exception as e:
            self.send_json(400, {"success": False, "message": str(e)})

    def log_message(self, fmt, *args):
        pass

class Server(ThreadingHTTPServer):
    allow_reuse_address = False
    daemon_threads = True

def monitor_parent_process(server, parent_pid):
    time.sleep(0.5)
    if os.name == "nt":
        kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel32.OpenProcess.argtypes = [ctypes.c_uint, ctypes.c_int, ctypes.c_uint]
        kernel32.OpenProcess.restype = ctypes.c_void_p
        kernel32.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint]
        kernel32.WaitForSingleObject.restype = ctypes.c_uint
        kernel32.CloseHandle.argtypes = [ctypes.c_void_p]
        kernel32.CloseHandle.restype = ctypes.c_int
        handle = kernel32.OpenProcess(0x00100000, False, parent_pid)
        if handle:
            try:
                while True:
                    result = kernel32.WaitForSingleObject(handle, 1000)
                    if result == 0:
                        print("[UTB HTTP] Game process exited; stopping WebHelper.", flush=True)
                        server.shutdown()
                        return
                    if result != 0x00000102:
                        server.shutdown()
                        return
            finally:
                kernel32.CloseHandle(handle)
        print("[UTB HTTP] Could not open parent process handle; using PID check.", flush=True)

    while True:
        if os.getppid() != parent_pid:
            print("[UTB HTTP] Game process exited; stopping WebHelper.", flush=True)
            server.shutdown()
            return
        time.sleep(1)

def main():
    global PORT, BIND_HOST, LAN_MODE

    try:
        if len(sys.argv) > 1:
            PORT = int(sys.argv[1])
        if PORT < 1 or PORT > 65535:
            raise ValueError("端口范围无效")
        LAN_MODE = len(sys.argv) > 2 and str(sys.argv[2]).lower() in ("1", "true", "yes", "lan")
        BIND_HOST = "0.0.0.0" if LAN_MODE else "127.0.0.1"
    except (TypeError, ValueError) as e:
        print("[UTB HTTP] Invalid startup arguments:", e, flush=True)
        sys.exit(2)

    state, existing = check_existing_server()
    if state == "existing":
        if bool(existing.get("lan")) != LAN_MODE:
            print("[UTB HTTP] Existing WebHelper uses a different LAN mode. Stop it before restarting.", flush=True)
            sys.exit(1)
        data = {
            "state": "running",
            "host": existing.get("host", BIND_HOST),
            "port": PORT,
            "pid": existing.get("pid", 0),
            "lan": LAN_MODE,
            "ip": existing.get("ip", "127.0.0.1"),
            "url": (existing.get("urls") or [""])[-1],
            "error": ""
        }
        try:
            with open(STATUS_FILE + ".tmp", "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False)
            os.replace(STATUS_FILE + ".tmp", STATUS_FILE)
        except OSError:
            pass
        print("[UTB HTTP] Existing WebHelper detected. Reusing.", flush=True)
        return

    if state == "occupied":
        print("[UTB HTTP] Port %d is occupied by another service. IPC files were not touched." % PORT, flush=True)
        sys.exit(1)

    try:
        server = Server((BIND_HOST, PORT), Handler)
    except OSError as e:
        print("[UTB HTTP] Port error:", e, flush=True)
        sys.exit(1)

    cleanup_ipc_files()
    write_status("starting")

    print("[UTB HTTP] Listening on %s:%d" % (BIND_HOST, PORT), flush=True)
    if LAN_MODE:
        print("[UTB HTTP] LAN access enabled. Local IP: %s" % get_lan_ip(), flush=True)
    for url in get_access_urls():
        print("[UTB HTTP] URL: " + url, flush=True)

    write_status("running")
    if allow_monitor:
        threading.Thread(
            target=monitor_parent_process,
            args=(server, PARENT_PID),
            name="UTB-Parent-Monitor",
            daemon=True
        ).start()

    try:
        server.serve_forever()
    finally:
        server.server_close()
        cleanup_ipc_files()
        print("[UTB HTTP] WebHelper stopped.", flush=True)

if __name__ == "__main__":
    main()