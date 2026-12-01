import assert from 'node:assert/strict';
import {mountViewer} from '../viewer.mjs';

function harness() {
  const elements = new Map(), handlers = new Map();
  const element = id => {
    if (!elements.has(id)) elements.set(id, {hidden: true, textContent:'', href:'', classList:{alert:false, remove() {this.alert=false;}, toggle(_,value){this.alert=value;}}, removeAttribute(key){this[key]='';}});
    return elements.get(id);
  };
  let emit, error, intervals = new Set(), subscriptions = 0, unsubscribed = 0, now = 100000;
  const viewer = mountViewer({
    document: {querySelector: element}, window: {addEventListener:(name,fn)=>handlers.set(name,fn), removeEventListener:name=>handlers.delete(name)},
    location: {hash:'#'+'a'.repeat(43)}, fetch:async()=>({ok:true,json:async()=>({projectId:'test'})}),
    initializeApp:()=>({}), getApps:()=>[], getFirestore:()=>({}), doc:()=>({}),
    onSnapshot:(_ref,options,onData,onError)=>{
      assert.equal(options.includeMetadataChanges,true);
      emit=onData; error=onError; subscriptions++;
      return ()=>{unsubscribed++;};
    },
    setInterval:fn=>{intervals.add(fn);return fn;},clearInterval:fn=>intervals.delete(fn),now:()=>now,
  });
  return {viewer,element,handlers, emit: raw=>emit({exists:()=>raw!==null,data:()=>raw,metadata:{fromCache:false}}),
    cache:raw=>emit({exists:()=>raw!==null,data:()=>raw,metadata:{fromCache:true}}),
    error:code=>error({code}),tick:()=>[...intervals].forEach(fn=>fn()),time:value=>now=value,
    stats:()=>({subscriptions,unsubscribed,timers:intervals.size})};
}
const active = () => ({latitude:20.6767,longitude:-103.3475,status:'active',alert:false,updatedAt:{toMillis:()=>99000},expiresAt:{toMillis:()=>110000}});

export async function runTests() {
  let passed=0;
  async function check(fn) { const h=harness(); await h.viewer.ready; try {await fn(h);passed++;} finally {h.viewer.dispose();} }
  await check(h=>{h.emit(active());assert.equal(h.element('#map').hidden,false);assert.match(h.element('#coordinates').textContent,/20.676700/);});
  await check(h=>{h.cache(active());assert.equal(h.element('#map').hidden,true);h.emit(active());assert.equal(h.element('#map').hidden,false);});
  await check(h=>{h.emit({...active(),alert:true});assert.equal(h.element('#card').classList.alert,true);h.emit(null);assert.equal(h.element('#card').classList.alert,false);assert.equal(h.element('#coordinates').textContent,'');assert.equal(h.stats().timers,0);});
  await check(h=>{h.emit(active());h.time(110001);h.tick();assert.equal(h.element('#map').hidden,true);assert.equal(h.stats().timers,0);});
  await check(h=>{h.emit(active());h.error('unavailable');assert.equal(h.element('#retry').hidden,false);assert.equal(h.element('#map').hidden,true);});
  await check(h=>{h.error('permission-denied');assert.equal(h.element('#retry').hidden,true);});
  await check(async h=>{h.emit(active());h.handlers.get('offline')();assert.equal(h.element('#coordinates').textContent,'');await h.handlers.get('online')();h.emit(active());assert.equal(h.element('#map').hidden,false);assert.equal(h.stats().subscriptions,2);});
  await check(async h=>{h.emit(active());h.handlers.get('pagehide')();await h.handlers.get('pageshow')({persisted:true});await Promise.resolve();await Promise.resolve();assert.equal(h.stats().subscriptions,2);h.emit({...active(),longitude:-103.35});assert.match(h.element('#coordinates').textContent,/-103.350000/);});
  await check(h=>{h.emit(active());h.emit({...active(),status:'ended'});assert.equal(h.element('#map').hidden,true);assert.equal(h.element('#updated').textContent,'');});
  await check(h=>{h.emit(active());h.emit(active());assert.equal(h.stats().timers,1);});
  await check(h=>{h.cache(null);assert.equal(h.stats().unsubscribed,0);h.emit(active());assert.equal(h.element('#map').hidden,false);});
  return {passed};
}
