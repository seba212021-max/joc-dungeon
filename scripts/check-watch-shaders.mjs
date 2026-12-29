// compilează și rulează shaderele ceasului în WebGL și le compară cu perechea Swift
import {createRequire} from 'module'; import fs from 'fs'; const require=createRequire(import.meta.url); const {chromium}=require('playwright');
const dir=process.argv[2]; const cases=JSON.parse(fs.readFileSync(dir+'/cazuri.json')); const b64=f=>'data:image/png;base64,'+fs.readFileSync(dir+'/'+f).toString('base64');
const src={}; for(const f of fs.readdirSync(dir)) if(f.endsWith('.glsl')) src[f.slice(0,-5)]=fs.readFileSync(dir+'/'+f,'utf8');
const imgs={}; for(const f of fs.readdirSync(dir)) if(f.endsWith('.png')) imgs[f]=b64(f);
const b=await chromium.launch(); const p=await b.newPage(); p.on('console',m=>m.text().includes('GPU stall')||console.log(m.text()));
if(process.argv[3]) await p.exposeFunction('ies',(n,d)=>{fs.writeFileSync(process.argv[3]+'/gpu-'+n+'.png',Buffer.from(d.split(',')[1],'base64'))});
const bad=await p.evaluate(async({cases,src,imgs})=>{
 const cv=document.createElement('canvas'); const gl=cv.getContext('webgl',{premultipliedAlpha:true,preserveDrawingBuffer:true,antialias:false}); let bad=0;
 gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL,gl.NONE); const tex={};
 const load=async(n,pre)=>{ const k=n+pre; if(tex[k]) return tex[k]; const i=new Image(); i.src=imgs[n]; await i.decode(); const F=n==='zgomot.png'?gl.LINEAR:gl.NEAREST; const t=gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D,t); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,pre); gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,i); for(const [a,v] of [[gl.TEXTURE_MIN_FILTER,F],[gl.TEXTURE_MAG_FILTER,F],[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D,a,v); t.w=i.width; t.h=i.height; return tex[k]=t; };
 const prog=(n)=>{ let s=src[n]; const names=[...new Set(s.match(/\b[ua]_\w+/g))]; const T={u_texture:'sampler2D',u_noise:'sampler2D',u_relief:'sampler2D',u_scene:'sampler2D',u_size:'vec2',u_center:'vec2',u_page:'vec2',u_clock:'float',u_ambient:'vec3',u_glint:'vec3',u_mist:'vec4',a_map:'vec4',a_light:'vec4',a_tint:'vec4',a_fade:'vec2',a_c:'vec4',a_k:'vec4',a_s:'vec4'};
  const ty=x=>T[x]||(/^u_l\d/.test(x)?'vec4':/^u_c\d/.test(x)?'vec3':'?'); const fs_='precision highp float; varying vec2 v_tex_coord;\n'+names.map(x=>'uniform '+ty(x)+' '+x+';').join('\n')+'\n'+s;
  const mk=(t,c)=>{const o=gl.createShader(t); gl.shaderSource(o,c); gl.compileShader(o); if(!gl.getShaderParameter(o,gl.COMPILE_STATUS)){console.log('EROARE '+n+': '+gl.getShaderInfoLog(o)); bad++;} return o;};
  const P=gl.createProgram(); gl.attachShader(P,mk(gl.VERTEX_SHADER,'attribute vec2 p; varying vec2 v_tex_coord; void main(){ v_tex_coord=p; gl_Position=vec4(p*2.0-1.0,0.0,1.0);}')); gl.attachShader(P,mk(gl.FRAGMENT_SHADER,fs_)); gl.linkProgram(P); return {P,ty}; };
 const buf=gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER,buf); gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([0,0,1,0,0,1,1,1]),gl.STATIC_DRAW);
 for(const n of Object.keys(src)) prog(n);
 for(const c of cases){ cv.width=c.w; cv.height=c.h; gl.viewport(0,0,c.w,c.h); gl.clearColor(0,0,0,0); gl.clear(gl.COLOR_BUFFER_BIT); const {P,ty}=prog(c.shader); gl.useProgram(P); const l=gl.getAttribLocation(P,'p'); gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l,2,gl.FLOAT,false,0,0); let u=0;
  for(const [k,v] of Object.entries(c.tex)){ gl.activeTexture(gl.TEXTURE0+u); const t=await load(v,k==='u_texture'&&c.shader==='corp'); gl.bindTexture(gl.TEXTURE_2D,t); gl.uniform1i(gl.getUniformLocation(P,k),u++); }
  for(const [k,v] of Object.entries(c.val)){ const L=gl.getUniformLocation(P,k); if(!L) continue; if(v.length===1) gl.uniform1f(L,v[0]); else gl['uniform'+v.length+'fv'](L,v); }
  gl.drawArrays(gl.TRIANGLE_STRIP,0,4); const g=new Uint8Array(c.w*c.h*4); gl.readPixels(0,0,c.w,c.h,gl.RGBA,gl.UNSIGNED_BYTE,g);
  const i=new Image(); i.src=imgs[c.expect]; await i.decode(); const q=document.createElement('canvas'); q.width=c.w; q.height=c.h; const x=q.getContext('2d',{willReadFrequently:true}); x.drawImage(i,0,0); const e=x.getImageData(0,0,c.w,c.h).data; let s=0,m=0,far=0;
  for(let y=0;y<c.h;y++) for(let X=0;X<c.w;X++) for(let k=0;k<3;k++){ const a=g[((c.h-1-y)*c.w+X)*4+k], b=e[(y*c.w+X)*4+k], d=Math.abs(a-b); s+=d; if(d>m)m=d; if(d>24)far++; }
  if(window.ies) await window.ies(c.name,cv.toDataURL()); const avg=s/(c.w*c.h*3), pc=100*far/(c.w*c.h*3), ok=avg<2.5&&pc<3; if(!ok) bad++; console.log((ok?'ok   ':'DIFERĂ ')+c.name+' medie '+avg.toFixed(2)+' departe '+pc.toFixed(2)+'%'); }
 return bad; },{cases,src,imgs}); await b.close(); process.exit(bad?1:0);
