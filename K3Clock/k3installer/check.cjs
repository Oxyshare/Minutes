process.chdir(__dirname);
const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({executablePath:'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
 try{
 const page=await browser.newPage({viewport:{width:760,height:710}});
 const errors=[];
 page.on('pageerror',err=>errors.push(err.message));
 page.on('request',r=>{if(r.url()!=='http://localhost:3000/')errors.push(r.url())});
 await page.route('http://localhost:3000/',r=>r.fulfill({contentType:'text/html',body:fs.readFileSync('../K3Clock-2.1.1-Setup.html')})); await page.goto('http://localhost:3000/');
 assert.equal(await page.locator('h1').textContent(),'纸上时钟 K3');
 assert.equal(await page.locator('header small').textContent(),'v2.1.1');
 await page.screenshot({path:'/tmp/k3setup.png'});
 assert(await page.locator('#pick').isEnabled());
 const previous=[];
 const unzip=(...args)=>require('node:child_process').execFileSync('unzip',args,{maxBuffer:2**21});
 for(const zip of ['v1.zip','v2.zip','../K3Clock-2.1.0-install.zip']){
   const files={};
   for(const entry of unzip('-Z1',zip).toString().trim().split('\n')){
     if(entry.startsWith('k3clock.koplugin/')){
       files[entry.split('/')[1]]=unzip('-p',zip,entry).toString('base64');
     }
   }
   previous.push(files);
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
  for(const version of previous){
    for(const n of Object.keys(contents))if(!(n in version))await target.removeEntry(n);
    for(const [file,b64] of Object.entries(version)){
      const writer=await (await target.getFileHandle(file,{create:true})).createWritable();
      await writer.write(Uint8Array.from(atob(b64),ch=>ch.charCodeAt(0)));await writer.close();
    }
    await pick.onclick();results.push(msg.textContent);
    await install.onclick();results.push(msg.textContent);
    for(const [n,sha] of Object.entries(contents)){
      const file=await (await target.getFileHandle(n)).getFile();
      if(sha!==await digest(await file.arrayBuffer()))throw Error('upgrade mismatch '+n);
    }
  }
  const handle=await target.getFileHandle("main.lua");
  const w=await handle.createWritable();await w.write('different');await w.close();
  await pick.onclick();results.push(msg.textContent);
  results.push(await (await handle.getFile()).text());
  return {results,contents};
 },previous);
 console.log(result.results);
 assert.match(result.results[0],/未同时找到/);assert.match(result.results[1],/待写入 11/);
 assert.match(result.results[2],/全部校验通过/);assert.match(result.results[3],/已安装此版本/);
 assert.match(result.results[4],/待写入 8/);assert.match(result.results[5],/全部校验通过/);assert.match(result.results[6],/待写入 6/);assert.match(result.results[7],/全部校验通过/);
 assert.match(result.results[8],/待写入 2 个文件/);assert.match(result.results[9],/全部校验通过/);
 assert.match(result.results[9],/工具 → 更多工具 → 纸上时钟 K3」/);
 assert.match(result.results[10],/不一致/);assert.equal(result.results[11],'different');
 const dir='../k3clock/k3clock.koplugin/';
 assert.equal(Object.keys(result.contents).length,11);
 for(const n of fs.readdirSync(dir)) assert.equal(result.contents[n],require('node:crypto').createHash('sha256').update(fs.readFileSync(dir+n)).digest('hex'));
 assert.deepEqual(errors,[]);
 console.log('All eleven plugin files independently matched. No network requests or page errors.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
