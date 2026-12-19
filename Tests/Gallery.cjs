const {chromium}=require('playwright')
const recipes=require('../FilmShelf/Catalog.json')
const assert=require('node:assert/strict')
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true})
 try {
  const context=await browser.newContext({viewport:{width:430,height:932},hasTouch:true,isMobile:true})
  const page=await context.newPage()
  await page.route('**/*',route=> {
   const req=route.request()
   if(req.resourceType()==='document' && new URL(req.url()).hostname==='fujixweekly.com') return route.continue()
   return route.abort()
  })
  for(const name of ['Kodachrome 64','Kodachrome 1','Indoor Angouleme','Vibrant Arizona','Expired Eterna · PRO Neg. Std','Noir']) {
    const r=recipes.find(it=>it.name===name)
    const res=await page.goto(r.source,{waitUntil:'domcontentloaded',timeout:30000})
    assert.ok(res.ok(),String(res.status()))
    const src=await page.locator('.entry-content img').evaluateAll(images=>images.map(i=>i.src.split('?')[0]))
    const matched=r.photos.filter(url=>src.includes(url.split('?')[0])).length
    console.log(name,'photo matches',matched,'of',r.photos.length)
    assert.equal(matched,r.photos.length)
  }
  const pic=await context.newPage()
  const urls=[...new Set([...recipes[0].photos.slice(0,4),...recipes.filter((r,i)=>i%12===2).map(r=>r.photos[0])])]
  let errors=0
  for(const url of urls){
    const result=await pic.evaluate(async url=>{
      const img=new Image(); img.src=url
      return Promise.race([img.decode().then(()=>[img.naturalWidth,img.naturalHeight]).catch(()=>null),new Promise(r=>setTimeout(()=>r(null),10000))])
    },url)
    if(!result){console.log('image failed',url);errors++}
  }
  console.log('Decoded',urls.length-errors,'of',urls.length)
  assert.equal(errors,0)
 } finally {await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
