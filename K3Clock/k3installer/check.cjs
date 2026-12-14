process.chdir(__dirname);
const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({executablePath:'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
 try{
 const page=await browser.newPage({viewport:{width:760,height:710}});
 const errors=[];
 page.on('pageerror',err=>errors.push(err.message));
 page.on('request',r=>{if(r.url()!=='http://localhost:3000/')errors.push(r.url())});
 await page.route('http://localhost:3000/',r=>r.fulfill({contentType:'text/html',body:fs.readFileSync('../K3Clock-Eco-Setup.html')})); await page.goto('http://localhost:3000/');
 await page.screenshot({path:'/tmp/k3setup.png'});
 assert(await page.locator('#pick').isEnabled());
 const previous={};
 const unzip=(...args)=>require('node:child_process').execFileSync('unzip',args);
 for(const entry of unzip('-Z1','v1.zip').toString().trim().split('\n')){
   if(entry.startsWith('k3clock.koplugin/') && entry.endsWith('.lua'))previous[entry.split('/')[1]]=unzip('-p','v1.zip',entry).toString('base64');
 }
 const result=await page.evaluate(async(previous)=>{
  const root=await (await navigator.storage.getDirectory()).getDirectoryHandle("koreader",{create:true});
  window.showDirectoryPicker=async()=>root;
  const results=[];
  await pick.onclick(); results.push(msg.textContent);
  await root.getFileHandle("reader.lua",{create:true});
  const plugins=await root.getDirectoryHandle("plugins",{create:true});
  await pick.onclick();results.push(msg.textContent);
  await install.onclick();results.push(msg.textContent);
  await pick.onclick();results.push(msg.textContent);
  const target=await plugins.getDirectoryHandle("k3clock.koplugin");
  const contents={};
  for await(const [n,h] of target.entries()) contents[n]=await digest(await (await h.getFile()).arrayBuffer());
  for(const [file,b64] of Object.entries(previous)){
    const writer=await (await target.getFileHandle(file)).createWritable();
    await writer.write(Uint8Array.from(atob(b64),ch=>ch.charCodeAt(0)));await writer.close();
  }
  await target.removeEntry("k3radio.lua");
  await pick.onclick();results.push(msg.textContent);
  await install.onclick();results.push(msg.textContent);
  for await(const [n,h] of target.entries())if(contents[n]!==await digest(await (await h.getFile()).arrayBuffer()))throw Error('upgrade mismatch '+n);
  const handle=await target.getFileHandle("main.lua");
  const w=await handle.createWritable();await w.write('different');await w.close();
  await pick.onclick();results.push(msg.textContent);
  results.push(await (await handle.getFile()).text());
  return {results,contents};
 },previous);
 console.log(result.results);
 assert.match(result.results[0],/未同时找到/);assert.match(result.results[1],/待写入 9/);
 assert.match(result.results[2],/全部校验通过/);assert.match(result.results[3],/已安装此版本/);
 assert.match(result.results[4],/待写入 4/);assert.match(result.results[5],/全部校验通过/);assert.match(result.results[6],/不一致/);assert.equal(result.results[7],'different');
 const dir='../k3clock/k3clock.koplugin/';
 assert.equal(Object.keys(result.contents).length,9);
 for(const n of fs.readdirSync(dir)) assert.equal(result.contents[n],require('node:crypto').createHash('sha256').update(fs.readFileSync(dir+n)).digest('hex'));
 assert.deepEqual(errors,[]);
 console.log('All nine plugin files independently matched. No network requests or page errors.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
