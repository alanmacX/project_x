// Render the public app catalog with the production recipe and the offline Previewer.
const fs=require('node:fs'),path=require('node:path'),sharp=require('sharp');
const {chromium}=require('playwright');
const root=path.resolve(__dirname,'..'),out=path.resolve(process.argv[2]||path.join(root,'output/current-template-catalog'));
const sample='design/hds-native-ui-v2-2026-11-27/assets/';
const fixtures={'portrait':sample+'sample-tabby.jpg','subject':sample+'sample-tabby-cutout.png',
  'cover':sample+'cover-3.jpg','rest':'design/pet-timetable/study/rest.webp',
  'peek':'design/pet-timetable/study/peek.webp','cheer':'design/pet-timetable/study/cheer.webp'};
(async()=>{
 fs.mkdirSync(out,{recursive:true});
 const input=await Promise.all(Object.entries(fixtures).map(async ([name,src])=>{
   const {data,info}=await sharp(path.join(root,src)).resize({width:290,height:290,fit:'inside',withoutEnlargement:true})
     .webp({quality:84}).toBuffer({resolveWithObject:true});
   return {key:'asset://'+name,extension:'.webp',data:data.toString('base64'),width:info.width,height:info.height};
 }));
 const browser=await chromium.launch({headless:true,executablePath:process.env.FRIDGE_CHROME||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'});
 try{
 const ctx=await browser.newContext({viewport:{width:1680,height:940},deviceScaleFactor:2,timezoneId:'Asia/Shanghai'});
 await ctx.route('**/*',route=>/^https?:/.test(route.request().url())?route.abort():route.continue());
 const page=await ctx.newPage();
 await page.setContent(`<!doctype html><html lang="zh-CN"><meta charset="UTF-8"><title>冰箱贴 · 模板总览</title><style>
 *{box-sizing:border-box}body{width:1680px;margin:0 auto;background:#eceae2;color:#212821;font:16px "PingFang SC",sans-serif;padding:50px 57px}
 header{padding:0 0 32px;border-bottom:1px solid #bcc0b3;margin-bottom:24px}h1{font-weight:650;letter-spacing:-2px;font-size:53px;margin:8px 0 10px}
 header p{margin:0;color:#4d594e;font-size:18px}small{font:14px ui-monospace,monospace;letter-spacing:.08em;color:#566154}
 .grid{display:grid;grid-template-columns:repeat(6,1fr);gap:23px 20px}.item{min-width:0;border-top:1px solid #c5c9bf;padding-top:8px}
 .item h2{font-size:21px;font-weight:650;margin:0;line-height:28px}.item code{display:block;font-size:12px;color:#5a665b;margin:3px 0 8px}.pair{display:grid;gap:6px}.pair svg{display:block;width:100%;height:auto;border-radius:12px;background:#e3e6dd}
 footer{margin:36px 0 0;padding-top:14px;border-top:1px solid #bcc0b3;color:#566154} 
 </style><header><small>FRIDGE MEMO / TEMPLATE INDEX</small><h1>冰箱贴 · 模板总览</h1><p id="summary"></p></header><main id="board" class="grid"></main><footer>每格上方为方形 2×2，下方为横向 2×4。名称下方是可用于批量改造的稳定 ID。</footer></html>`);
 for(const src of ['shared-models.js','shared-materials.js','capabilities.js','renderer.js','preview-data.js'])
   await page.addScriptTag({path:path.join(root,'previewer',src)});
 const catalog=await page.evaluate(async assets=>{
   const get=n=>FridgeCore.load(n),schema=get('CardSchema'),factory=get('TemplateFactory'),defs=get('CardTemplate');
   const list=defs.CARD_TEMPLATES, time=Date.parse('2026-12-03T10:08:00+08:00'), ids=()=>String(++count);
   let count=0;
   await Promise.all([['TemplateDigits',FridgeMaterials.template_digits],['PetCourseNumbers',FridgeMaterials.pet_course_numbers]].filter(x=>x[1]).map(async ([name,url])=>{
     const f=new FontFace(name,'url('+url+')'); document.fonts.add(await f.load());
   }));
   const sample=(block,id,depth=0)=>{
     if(block.k==='weatherLocal')block.weatherSnapshot={source:'metno',city:'杭州',celsius:14,condition:'多云',attributions:[],observedAt:time,fetchedAt:time,expiresAt:time+10800000};
     if(block.k==='battery')Object.assign(block,{percent:72,charging:false,chargeState:'discharging'});
     if(block.k==='countdown'||block.k==='anniversary')Object.assign(block,{title:block.k==='countdown'?'周末出发':'相伴时光',date:block.k==='countdown'?'2026-12-22':'2024-11-20',seed:'2024-11-20'});
     if(block.k==='agenda')block.events=[{id:'a'+depth,title:'工作室开放',location:'A302',start:time+1800000,end:time+5400000,allDay:false},{id:'b'+depth,title:'整理展览照片',location:'家',start:time+9000000,end:time+12600000,allDay:false}];
     if(block.k==='timetable')Object.assign(block,{semester:'2026-11-30',courses:[['设计基础','A101','09:00','10:30'],['影像实验','工作室','13:30','15:10'],['材料与工艺','B202','16:20','17:50']].map(([name,room,start,end],i)=>({id:'c'+i,name,room,start,end,day:4,firstWeek:1,lastWeek:18,parity:0}))});
     if(block.k==='album')Object.assign(block,{albumId:'demo',albumCover:'asset://cover',albumBackground:'asset://cover',title:'Letters from the Sea',artist:'海风电台',
       albumItems:[{id:'demo',cover:'asset://cover',background:'asset://cover',title:'Letters from the Sea',artist:'海风电台',tint:'#8A5340'}]});
   };
   const dimensions=Object.fromEntries(assets.map(a=>[a.key,{width:a.width,height:a.height}]));
   const keys=new Set(assets.map(a=>a.key));
   const board=document.getElementById('board');
   for(const [index,item] of list.entries()){
     const tile=document.createElement('section');tile.className='item';
     const title=document.createElement('h2');title.textContent=String(index+1).padStart(2,'0')+'  '+item.name;
     const key=document.createElement('code');key.textContent=item.id;tile.append(title,key);
     const pair=document.createElement('div');pair.className='pair';tile.append(pair);
     for(const aspect of [1,2]){
       const [card]=factory.makeTemplateCards(item.id,aspect,ids,time);
       [card.capability,...(card.template.sources||[])].forEach((c,i)=>sample(c,item.id,i));
       if(defs.isPetTemplate(item.id)){
         factory.applyPetTemplatePortrait(card,'asset://rest',ids);
         factory.applyPetPoseAssets(card,['rest','peek','cheer'].map(pose=>({pose,src:'asset://'+pose})),ids);
       }else if(/portrait|memory|zine|photo|depth/.test(item.id)){
         const el=new schema.CanvasElement();Object.assign(el,{id:ids(),kind:'image',src:'asset://portrait',depthForeground:'asset://subject',depthEnabled:true,depthSourceAspect:dimensions['asset://portrait'].width/dimensions['asset://portrait'].height});
         card.elements=[el];
       }
       const state=schema.defaultState();state.canvasAspect=aspect;state.cards=[card];
       const scene=get('TemplateScene').cardTemplateScene(card,time);
       const uses=new Set(scene.marks.filter(m=>m.kind==='image'&&keys.has(m.src)).map(m=>m.src));
       state.background=schema.normalizeBackground({mode:'solid',color:scene.background,frameStyle:'none'});
       const rendered=FridgeWeb.renderPackage({state,assets:assets.filter(a=>uses.has(a.key)),assetDimensions:dimensions},240,time,{squareFrame:true,namespace:'i'+index+'s'+aspect});
       if(rendered.issues.length||!scene.marks.length)throw Error(item.id+' could not render: '+rendered.issues.join(','));
       pair.insertAdjacentHTML('beforeend',rendered.svg);
     }
     board.append(tile);
   }
   const singles=list.filter(t=>t.kind!=='ensemble').length;
   document.getElementById('summary').textContent=singles+' 款单卡  /  '+(list.length-singles)+' 款一体表盘  /  '+list.length+' 款当前可选  ·  示例数据';
   return list.map(({id,name,kind})=>({id,name,kind}));
 },input);
 await page.evaluate(()=>document.fonts.ready);
 if(await page.locator('.pair > svg').count()!==catalog.length*2)throw Error('Missing thumbnail');
 await page.screenshot({path:path.join(out,'templates-overview.png'),fullPage:true,animations:'disabled'});
 fs.writeFileSync(path.join(out,'templates-index.tsv'),'序号\t名称\tID\t类别\n'+catalog.map((t,i)=>[i+1,t.name,t.id,t.kind].join('\t')).join('\n')+'\n');
 console.log(catalog.length+' templates rendered in both sizes');
 }finally{await browser.close();}
})().catch(err=>{console.error(err);process.exitCode=1;});
