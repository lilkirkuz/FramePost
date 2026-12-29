import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import assert from 'node:assert/strict'
const p=spawn('node',['server.mjs','--no-open'])
const url=String((await once(p.stdout,'data'))[0]).split(' ')[2].split('\n')[0]
const b=await chromium.launch({channel:'chrome',headless:true})
try {
 const a=await b.newPage()
 a.on('pageerror',console.error)
 await a.addInitScript(()=>{
 navigator.mediaDevices.getDisplayMedia=async()=>{
 const c=document.createElement('canvas'),ctx=c.getContext('2d')
 setInterval(()=>{ctx.fillStyle='hsl('+Math.random()*360+',80%,60%)';ctx.fillRect(0,0,300,150)},100)
 return c.captureStream(10)
 }
 })
 await a.goto(url)
 await a.click('#start')
 await a.waitForSelector('#live',{timeout:5000})
 const link=await a.inputValue('#link')
 const v=await b.newPage({viewport:{width:375,height:720}})
 await v.goto(link)
 await v.waitForSelector('img',{timeout:5000})
 const read=()=>v.locator('img').evaluate(i=>[i.naturalWidth,i.src])
 const before=await read()
 await v.waitForTimeout(2200)
 const after=await read()
 assert.equal(after[0],300)
 assert.notEqual(before[1],after[1])
 const frame=new URL('/frame',link)
 assert.equal((await fetch(frame)).status,403)
 await a.click('#stop')
 await v.waitForSelector('img',{state:'hidden',timeout:4000})
 await a.click('#start')
 await a.waitForSelector('#live')
 assert.notEqual(link,await a.inputValue('#link'))
 assert.equal((await fetch(frame,{headers:{Authorization:'Bearer '+new URL(link).hash.slice(1)}})).status,403)
 console.log('PASS browser: update, auth, stop, rotation')
}finally{await b.close();p.kill()}
