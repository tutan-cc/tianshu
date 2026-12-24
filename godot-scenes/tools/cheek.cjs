// Reproduce the optional cheek adjustment as a separate mesh for review.
const fs = require('fs'), path = require('path'), R = path.resolve(__dirname, '..')
function read(file){
 const buffer=fs.readFileSync(R+'/'+file),L=buffer.readUInt32LE(12),info=JSON.parse(buffer.subarray(20,20+L)),base=28+L
 function att(i){
  const a=info.accessors[i],v=info.bufferViews[a.bufferView]
  if(v.byteStride)throw Error('interleaved')
  const Constructor={5125:Uint32Array,5123:Uint16Array,5126:Float32Array,5121:Uint8Array}[a.componentType]
  return new Constructor(buffer.buffer,buffer.byteOffset+base+(a.byteOffset||0)+(v.byteOffset||0),a.count*{SCALAR:1,VEC3:3,VEC2:2,VEC4:4}[a.type])
 }
 function get(name){
  const nd=info.nodes.find(x=>x.name===name),p=info.meshes[nd.mesh].primitives[0]
  return {p:att(p.attributes.POSITION),n:att(p.attributes.NORMAL),uv:att(p.attributes.TEXCOORD_0),i:att(p.indices),h:(nd.translation||[0,0,0])[1]}
 }
 return {buffer,get,info}
}
function smooth(a,b,v){let t=Math.min(1,Math.max(0,(v-a)/(b-a)));return t*t*(3-2*t)}
const sq=x=>x*x,ga=x=>Math.exp(-sq(x))
function field(x,y,z){
 // Units here are mm; preserve the orbital rim, eyelids, hairline, lower mandible, and the pinna.
 let a=Math.abs(x),s=Math.sign(x),front=smooth(-14,24,z)
 const arch=smooth(38,70,a)*ga((y-1651.8)/(y>1651.8?26.5:33.5))*front
 const body=ga((a-51.2)/18.3)*smooth(20,40,a)*ga((y-1651.5)/23.7)*smooth(28,86,z)
 const lower=ga((a-55)/14)*ga((y-1620)/14)*smooth(32,74,z)
 let lock=smooth(1597,1616,y)*smooth(1693,1676,y)*(1-smooth(1655,1668,y)*smooth(63,44,a))
 return [s*(5.85*arch+.49*body)*lock, .62*body*lock, (2.17*body+.80*arch*smooth(55,80,z)-.39*lower)*lock]
}
const sub=(a,b)=>a.map((v,i)=>v-b[i])
const cross=(a,b)=>a.map((_,i)=>a[(i+1)%3]*b[(i+2)%3]-a[(i+2)%3]*b[(i+1)%3])
function correct(src,dst){
 let model=read(src),{p,n,h}=model.get('Portrait'),cnt=0,max=0
 for(let k=0;k<p.length;k+=3){
  let w=[p[k]*1000,(p[k+1]+h)*1000,p[k+2]*1000],off=field(...w)
  if(Math.hypot(...off)<.0001)continue
  let J=[0,1,2].map(j=>{
    const a=[...w],b=[...w];a[j]+=.02;b[j]-=.02
    return sub(field(...a),field(...b)).map((d,i)=>d/.04+(i===j?1:0))
  })
  const C=[cross(J[1],J[2]),cross(J[2],J[0]),cross(J[0],J[1])]
  const N=[0,1,2].map(d=>C[0][d]*n[k]+C[1][d]*n[k+1]+C[2][d]*n[k+2])
  const length=Math.hypot(...N)
  for(let j=0;j<3;j++){n[k+j]=N[j]/length;p[k+j]+=off[j]*.001}
  cnt++;max=Math.max(max,Math.abs(off[0]))
 }
 console.log('new portrait',cnt,'changed vertices; maximum per side',max)
 if(!n.every(Number.isFinite)||!p.every(Number.isFinite))throw Error('not finite')
 fs.writeFileSync(dst,model.buffer)
}

const dir = path.join(R, 'build')
fs.mkdirSync(dir, {recursive:true})
correct('atelier/LinYue.glb', path.join(dir, 'LinYue-Malar.glb'))
