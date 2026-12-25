// ---------- Bottle renderer: a studio, a solid of revolution, glass that refracts. Units: millimetres, linear light.
const D2R=Math.PI/180,R2D=180/Math.PI;
const clamp=(v,a,b)=>v<a?a:v>b?b:v,ss=(a,b,v)=>{let t=clamp((v-a)/(b-a),0,1);return t*t*(3-2*t)},mix=(a,b,t)=>a+(b-a)*t;
function pchip(p){let n=p.length,h=[],d=[],m=[];for(let i=0;i<n-1;i++){h[i]=p[i+1][0]-p[i][0]||1e-6;d[i]=(p[i+1][1]-p[i][1])/h[i]}
 m[0]=d[0];m[n-1]=d[n-2];for(let i=1;i<n-1;i++)m[i]=d[i-1]*d[i]<=0?0:3*(h[i-1]+h[i])/((2*h[i]+h[i-1])/d[i-1]+(h[i]+2*h[i-1])/d[i]);
 return y=>{let i=0;while(i<n-2&&p[i+1][0]<y)i++;let t=clamp((y-p[i][0])/h[i],0,1),t2=t*t,t3=t2*t;return(2*t3-3*t2+1)*p[i][1]+(t3-2*t2+t)*h[i]*m[i]+(3*t2-2*t3)*p[i+1][1]+(t3-t2)*h[i]*m[i+1]}}
const STEP=.2;
// radius and slope tables between y0 and y1
function solid(f,y0,y1,smooth=1.2){let n=Math.ceil((y1-y0)/STEP)+1,r=new Float32Array(n),s=new Float32Array(n);
 for(let i=0;i<n;i++)r[i]=f(y0+i*STEP);let w=Math.max(1,Math.round(smooth/STEP));
 for(let i=0;i<n;i++){let a=Math.max(0,i-w),b=Math.min(n-1,i+w);s[i]=(r[b]-r[a])/((b-a)*STEP)}
 return{y0,y1,n,r,s,max:Math.max(...r)}}
const at=(t,a,y)=>{let i=(y-t.y0)/STEP;if(i<=0)return a[0];if(i>=t.n-1)return a[t.n-1];let k=i|0;return a[k]+(a[k+1]-a[k])*(i-k)};
const PROF={};
function glassSolid(shape){return PROF[shape]??=(()=>{let a=SHAPES[shape],f=pchip(a.p);return{...solid(f,0,a.H),H:a.H}})()}
// ---------- the studio, by direction: azimuth (0 = the viewer, +-180 = behind the bottle), elevation, softness in degrees
function env(az,el,b,q=1){
 let k=ss(-101-b,-97+b,az)*(1-ss(-61-b,-57+b,az))*ss(-46-b,-40+b,el)*(1-ss(50-b,55+b,el));
 let L=k*17*(.55+.45*ss(-45,45,el))*(.82+.18*ss(-100,-60,az));
 k=ss(108-b,111+b,az)*(1-ss(127-b,130+b,az))*ss(-40-b,-34+b,el)*(1-ss(44-b,50+b,el));L+=k*7.5;
 k=ss(-34-b,-30+b,az)*(1-ss(-25-b,-21+b,az))*ss(-30-b,-24+b,el)*(1-ss(38-b,44+b,el));L=(L+k*1.6)*q;
 let g=(180-Math.abs(az))/(q<1?41:50+b);
 L+=(q<1?.045:.09)+(q<1?1.04:.26)*Math.exp(-g*g)*(1-.45*ss(12,65,Math.abs(el)));
 g=(az+38)/42;L+=.2*Math.exp(-g*g)*(1-.6*ss(10,60,Math.abs(el)));g=(az-66)/26;L+=.12*Math.exp(-g*g);
 L+=ss(35,88,el)*.3-ss(20,70,-el)*.06;
 return L}
// diffuse light on paper and foil
function lit(nx,ny,nz){let a=nx*-.79+ny*-.26+nz*.55,f=nx*.34+ny*-.1+nz*.93;
 return(.40+.5*Math.max(0,(a+.3)/1.3)+.2*Math.max(0,f))*(.66+.34*Math.pow(Math.max(0,nz),.55))*1.08}
// value noise, for grain and the hand of the glass
const NS=new Float32Array(65536);{let s=12345;for(let i=0;i<65536;i++){s=(s*1103515245+12345)&0x7fffffff;NS[i]=s/0x7fffffff}}
function noise(x,y){let i=Math.floor(x),j=Math.floor(y),u=x-i,v=y-j;u=u*u*(3-2*u);v=v*v*(3-2*v);let h=(a,b)=>NS[((a&255)+(b&255)*256)];
 return(h(i,j)*(1-u)+h(i+1,j)*u)*(1-v)+(h(i,j+1)*(1-u)+h(i+1,j+1)*u)*v-.5}
const LIN=new Float32Array(256);for(let i=0;i<256;i++){let c=i/255;LIN[i]=c<=.04045?c/12.92:Math.pow((c+.055)/1.055,2.4)}
const ENC=new Uint8Array(4097);for(let i=0;i<=4096;i++){let c=i/4096;ENC[i]=Math.round(255*(c<=.0031308?c*12.92:1.055*Math.pow(c,1/2.4)-.055))}
const knee=v=>v<.72?v:.72+.28*(1-Math.exp(-(v-.72)/.28));
const lin3=h=>[1,3,5].map(i=>LIN[parseInt(h.slice(i,i+2),16)]);
const n15=1.5;
// azimuth of the surface at u = x/r; q flattens the flask, c is the corner of a square one
function theta(u,q,c){if(c<1){let a=Math.abs(u),f=1-c;if(a<f)return 15*D2R*u/f;return Math.sign(u)*(15*D2R+Math.asin(clamp((a-f)/c,0,.9999))*.833)}
 let t=Math.asin(clamp(u,-.9999,.9999));return q<1?Math.atan(q*Math.tan(t)):t}
// ---------- one part of revolution blended into the picture
function raster(I,t,shade,o={}){let{W,Hh,S,X0,Y0,px}=I,{flat=1,corner=1,kTop=-.02,kBot=.09,H=I.H}=o,j0=Math.max(0,Math.floor((t.y0-2-Y0)*S)),j1=Math.min(Hh,Math.ceil((t.y1+t.max*.12+2-Y0)*S)),out=[0,0,0,0],low=null;
 // the foot rounds under: for each column, the lowest point one sees
 if(o.foot){let k=kBot*(corner<1?.35:flat);low=new Float32Array(W*2);for(let i=0;i<W;i++){let x=(i+.5)/S+X0,b=-1e9,yb=t.y1;for(let y=t.y1;y>t.y1-16;y-=.1){let r=at(t,t.r,y),u=x/r;if(u*u>=1)continue;let g=y+k*r*Math.sqrt(1-u*u);if(g>b){b=g;yb=y}}low[i*2]=b;low[i*2+1]=yb}}
 for(let j=j0;j<j1;j++){let ys=(j+.5)/S+Y0,k=mix(kTop,kBot,clamp(ys/H,0,1))*(corner<1?.35:flat);
  for(let i=0;i<W;i++){let x=(i+.5)/S+X0;if(Math.abs(x)>t.max+1)continue;let y=ys,r=0,c=0;
   for(let q=0;q<3;q++){r=at(t,t.r,y);let u=x/r;c=u*u<1?Math.sqrt(1-u*u):0;y=ys-k*r*c}
   let under=1e9;if(low&&ys>t.y1-14&&low[i*2]>0){let hi=low[i*2+1],lo=Math.min(hi,ys-k*t.max-1);under=(low[i*2]-ys)*S+.5;if(under<=0)continue;for(let q=0;q<9;q++){let m=(lo+hi)/2,R=at(t,t.r,m),u=x/R,g=m+k*R*(u*u<1?Math.sqrt(1-u*u):0);g>ys?hi=m:lo=m}y=(lo+hi)/2;r=Math.max(at(t,t.r,y),Math.abs(x)*(under<1?1:0))}
   if(o.flute){r*=1+o.flute(x/r,y)}
   let cov=Math.min((r-Math.abs(x))*S+.5,under<1e8?under:(t.y1-y)*S+.5,(y-t.y0)*S+.5);if(cov<=0)continue;cov=Math.min(cov,1);
   let u=clamp(x/r,-.9995,.9995);shade(x,y,u,r,at(t,t.s,y),out);
   let a=out[3]*cov,p=(j*W+i)*4,b=1-a;px[p]=out[0]*cov+px[p]*b;px[p+1]=out[1]*cov+px[p+1]*b;px[p+2]=out[2]*cov+px[p+2]*b;px[p+3]=a+px[p+3]*b}}}
// reflection of the studio at a point: returns light, before Fresnel
function mirror(nx,ny,nz,b){let rx=2*nz*nx,ry=2*nz*ny,rz=2*nz*nz-1;return env(Math.atan2(rx,rz)*R2D,Math.asin(clamp(-ry,-1,1))*R2D,b)}
const fresnel=(c,f0)=>f0+(1-f0)*Math.pow(1-c,5);
// ---------- materials
function glassShade(b,t){let{glass,wall=3.4,liquid,level=60,punt=22,ao=[],label,flat=1,corner=1,see=.12}=b,H=t.H,g=glass,l=liquid,foot=t.r[t.n-1],pr=foot*.86,base=b.base??5;
 return(x,y,u,r,s,out)=>{
  let w=1.1*noise(x*.055+3,y*.02+7)+.5*noise(x*.16,y*.06); // the hand of the glass
  let th=theta(u,flat,corner)+w*D2R,sn=Math.sin(th),cs=Math.cos(th),gx=s*(flat<1?mix(flat,1,sn*sn):1),m=1/Math.sqrt(1+gx*gx),nx=sn*m,ny=-gx*m+w*.006,nz=cs*m;
  let F=Math.min(.24,fresnel(nz,.043)),R=mirror(nx,ny,nz,1.2)*F;
  let full=l&&y>level,ri=Math.max(1,r-wall*(corner<1?1.2:1)),au=Math.abs(u),sg=u<0?-1:1,el=Math.asin(clamp(-ny,-1,1))*R2D;
  let Tr,Tg,Tb,az,dep=corner<1?.86:flat,pg,pl=0,bk;
  if(full){ // a rod of liquid in its glass
   let a=Math.asin(clamp(Math.abs(sn),0,.9999)),a2=Math.asin(Math.sin(a)/1.37),d=2*(a-a2);az=sg*-(180-d*R2D);
   pl=2*ri*Math.cos(a2)*dep;pg=2*wall/Math.max(.35,Math.cos(a2));bk=env(az,el*-.55,6,.22)}
  else{let a=Math.asin(clamp(Math.abs(sn),0,.9999)),a2=Math.asin(Math.sin(a)/n15),k=ri/r,q=Math.sin(a)/n15/k;
   if(q<1/n15&&q<1){let be=Math.asin(q),ga=Math.asin(clamp(q*n15,0,.9999)),d=2*((a-a2)-(ga-be));az=sg*-(180-d*R2D);pg=2*(r*Math.cos(a2)-ri*Math.cos(be))}
   else{let be=Math.asin(clamp(q,0,1)),d=2*(a-a2)*R2D-(180-2*be*R2D);az=sg*(180+d);if(az>180)az-=360;if(az<-180)az+=360;pg=2*Math.max(.5,r*Math.cos(a2)-ri*Math.cos(be));if(!l||true)pg*=1.1}
   bk=env(az,el*-.35,5,.45)}
  if(corner<1&&full){let e=(1-au)*r,q=(e-5)/.8,v=(e-7)/.8;if(e<5){pl*=.06;bk*=mix(.55,1,ss(0,4,e))}bk*=1-.6*Math.exp(-q*q);bk+=.35*Math.exp(-v*v)}
  // the foot: thick glass, and the hollow under it
  let up=H-y,shape=1;if(up<base){pl*=mix(.34,.8,ss(base*.72,base,up));pg+=wall*2.4;let q=(up-base*.86)/1.1;bk*=1-.42*Math.exp(-q*q)*(g[1]>.05?0:1)-.2*ss(1.6,0,up)}
  if(punt&&up<punt+base&&Math.abs(x)<pr){let h=clamp((up-base*.5)/punt,0,1),rp=pr*Math.pow(1-Math.pow(h,1.5),.62);if(Math.abs(x)<rp){let v=x/rp,ch=Math.sqrt(1-v*v),k=rp/Math.max(rp,ri);
    pl*=mix(1,1-k*.62,ch>0?Math.min(1,ch*2.4):0);let e=env((v<0?1:-1)*(180-70*Math.abs(v)),20-50*h,14,.2);bk=mix(bk,e*(.55+.45*ch),l&&g[1]<=.05?.5:.7);
    let rim=clamp(Math.min(rp-Math.abs(x),punt*(1-h)*.7+.2)/2.2,0,1),dk=g[1]>.05;bk*=dk?mix(.8,.30+.22*h,rim):mix(.42,.94,Math.sqrt(rim))}}
  Tr=Math.exp(-g[0]*pg);Tg=Math.exp(-g[1]*pg);Tb=Math.exp(-g[2]*pg);
  if(full||pl>0){Tr*=Math.exp(-l[0]*pl);Tg*=Math.exp(-l[1]*pl);Tb*=Math.exp(-l[2]*pl)}
  // the far wall mirrors the studio back
  let f2=.05*(full?.55:1),R2=0;if(up>4){let nb=-Math.sin(th*.96),cb=Math.cos(th*.96);R2=mirror(nb*m,ny*.6,cb*m,full?6:2)*f2;if(!full){R+=mirror(Math.sin(th*1.05)*m,ny,Math.max(.02,Math.cos(th*1.05))*m,2)*F*.55}}
  // the surface of the liquid
  if(l&&!b.hideLevel){let z=y-level;if(Math.abs(z)<1.5){let e=1-Math.abs(z)/1.5;bk=mix(bk,z<0?1.25:.35,e*.75)}}
  // shade cast by what is laid on the glass
  let A=1;for(const e of ao){let z=(y-e)/2.6;if(z>0&&z<1)A*=mix(.5,1,ss(0,1,z))}
  let sh=label?label.shadow(th,y,x):0;A*=1-.5*sh;
  let st=full?1-see:l?Math.min(.05,1-see):1-see; // share of the light that comes from the studio, the rest from the page
  bk*=mix(.82,1.08,y/H);let bent=ss(14,52,180-Math.abs(az)),hair=1-.55*ss(1.3,.2,(1-au)*r);st=mix(st,1,bent);let tm=(Tr+Tg+Tb)/3*(1-F);
  out[0]=(R+Tr*(1-F)*(bk*st+R2))*A;out[1]=(R+Tg*(1-F)*(bk*st+R2))*A;out[2]=(R+Tb*(1-F)*(bk*st+R2))*A;out[3]=1-(1-st)*tm*A*hair;out[0]*=hair;out[1]*=hair;out[2]*=hair;
  if(label)label.over(th,x,y,nx,ny,nz,out)}}
// paper (and gold) wrapped round the glass
function makeLabel(img,foil,{y0,y1,half,paper='matte',S,flatmm=0}){let w=img.width,h=img.height,d=img.getContext('2d').getImageData(0,0,w,h).data,g=foil?foil.getContext('2d').getImageData(0,0,w,h).data:null;
 let sw=Math.ceil(w/4)+16,sh=Math.ceil(h/4)+16,A=new Float32Array(sw*sh);for(let j=0;j<h;j+=4)for(let i=0;i<w;i+=4)A[(8+(j>>2))*sw+8+(i>>2)]=d[(j*w+i)*4+3]/255;
 let rad=Math.max(1,Math.round(w/4/26));for(let q=0;q<2;q++){let B=new Float32Array(A.length);for(let j=0;j<sh;j++)for(let i=0;i<sw;i++){let s=0,n=0;for(let k=-rad;k<=rad;k++){let z=i+k;if(z>=0&&z<sw)s+=A[j*sw+z];n++}B[j*sw+i]=s/n}for(let j=0;j<sh;j++)for(let i=0;i<sw;i++){let s=0,n=0;for(let k=-rad;k<=rad;k++){let z=j+k;if(z>=0&&z<sh)s+=B[z*sw+i];n++}A[j*sw+i]=s/n}}
 const smp=(D,x,y,o)=>{x-=.5;y-=.5;let i=Math.floor(x),j=Math.floor(y),u=x-i,v=y-j,r=0,gg=0,b=0,a=0;for(let q=0;q<4;q++){let X=i+(q&1),Y=j+(q>>1);if(X<0||Y<0||X>=w||Y>=h)continue;let W=(q&1?u:1-u)*(q>>1?v:1-v),p=(Y*w+X)*4,al=D[p+3]/255*W;r+=LIN[D[p]]*al;gg+=LIN[D[p+1]]*al;b+=LIN[D[p+2]]*al;a+=al}if(a>0){o[0]=r/a;o[1]=gg/a;o[2]=b/a}o[3]=a;return a};
 let c=[0,0,0,0],f=[0,0,0,0],f1=[0,0,0,0],px=w/(2*half);
 return{shadow(th,y,x){let X=(flatmm?(x/flatmm+.5)*w:(th*R2D+half)*px)/4+8-rad*.5,Y=(y-y0)/(y1-y0)*h/4+8-rad*.7,i=X|0,j=Y|0;return i<0||j<0||i>=sw||j>=sh?0:A[j*sw+i]},
  over(th,x,y,nx,ny,nz,out){let U=flatmm?(x/flatmm+.5)*w:(th*R2D+half)*px,V=(y-y0)/(y1-y0)*h;if(U<-1||V<-1||U>w+1||V>h+1)return;let a=smp(d,U,V,c);if(a<=.003)return;
   let e=lit(nx,ny,nz),gr=paper=='matte'?1+.045*noise(U*.55*900/w,V*.55*900/w)+.05*noise(U*.12*900/w,V*.1*900/w):1+.01*noise(U,V);
   // the cut of the paper catches the light on one side
   let ed=a-smp(d,U-1.2,V-1.2,f1);e*=gr*(1+clamp(ed,-1,1)*.28);
   let sheen=mirror(nx,ny,nz,paper=='satin'?12:26)*(paper=='satin'?.02:.0045);
   let R=c[0]*e+sheen,G=c[1]*e+sheen,B=c[2]*e+sheen;
   if(g&&smp(g,U,V,f)>.02){let k=f[3],q=smp(g,U-1,V-1.1,f1);let em=clamp(k-q,-1,1),l=mirror(nx-em*.10,ny-em*.16,nz,16)*.34+.30+em*.35;l=Math.max(.05,l);let gd=f;R=mix(R,gd[0]*l*1.9,k);G=mix(G,gd[1]*l*1.9,k);B=mix(B,gd[2]*l*1.9,k)}
   out[0]=R*a+out[0]*(1-a);out[1]=G*a+out[1]*(1-a);out[2]=B*a+out[2]*(1-a);out[3]=a+out[3]*(1-a)}}}
// foil, tin, wax, lacquer: colour, how much it mirrors, how soft
function skin(col,{metal=.5,rough=14,rings=[],bottom=1e9,crumple=0,flat=1,corner=1,tex=null,flutes=0,band=null}={}){let c0=lin3(col),bc=band?lin3(band[2]):null;
 return(x,y,u,r,s,out)=>{let th=theta(u,flat,corner),c=c0;if(tex)c=tex(th,y,c0);if(band&&y>band[0]&&y<band[1])c=bc;
  if(flutes)th+=Math.sin(th*21)*flutes(y);
  if(crumple)th+=crumple*.05*noise(th*9,y*.35)+crumple*.03*noise(th*30,y*.12);
  let sn=Math.sin(th),cs=Math.max(.02,Math.cos(th)),dy=0;for(const q of rings){let z=(y-q)/.55;dy+=-z*Math.exp(-z*z)*.5}
  if(crumple)dy+=crumple*.12*noise(th*7+9,y*.6);
  let m=1/Math.sqrt(1+(s+dy)*(s+dy)),nx=sn*m,ny=-(s+dy)*m,nz=cs*m,e=lit(nx,ny,nz),L=mirror(nx,ny,nz,rough),F=fresnel(nz,.045);
  let edge=y>bottom-.5?.55:1,d=(1-metal)*e*edge,sp=(L*.27+.10)*metal*edge,g=L*F*(rough<10?.9:.5);
  out[0]=c[0]*(d+sp*1.35)+g;out[1]=c[1]*(d+sp*1.35)+g;out[2]=c[2]*(d+sp*1.35)+g;out[3]=1}}
const woodTex=(th,y,c)=>{let n=noise(th*24,y*.05)*.6+noise(th*70,y*.12)*.35;return c.map(v=>v*(1+n*.75))};
const corkTex=(th,y,c)=>{let n=noise(th*13,y*1.1),m=noise(th*30+5,y*2.4);let k=1+.35*n-(m>.27?.55*(m-.27)*4:0);return c.map(v=>v*clamp(k,.3,1.3))};
// ---------- the whole bottle, `h` pixels for 300 units
function renderBottle(b,h,{legible=false}={}){let t=glassSolid(b.shape),H=t.H,size=b.size||286,S=h/300*size/H,over=b.over||0,pad=2,W=Math.ceil((t.max*2+(b.wide||0)*2)*S)+pad*2,foot=6,Hh=Math.ceil(h+foot*h/300),I={W,Hh,S,H,X0:-W/2/S,Y0:H-(296*h/300)/S,px:new Float32Array(W*Hh*4)};
 let g={flat:b.flat||1,corner:b.corner||1},bb={...b};
 if(b.label){let L=b.label,r=at(t,t.r,(L.y0+L.y1)/2),k=Math.max(1,1.35*S*(legible?1:1)),half=L.half,arc=L.flatmm?L.flatmm/2:r*half*D2R,w=Math.max(40,Math.round(2*arc*k)),hh=Math.round((L.y1-L.y0)*k),c=canvas(w,hh),f=L.foil===false?null:canvas(w,hh);L.draw(c.getContext('2d'),f&&f.getContext('2d'),w,hh,2*arc,L.y1-L.y0);bb.label=makeLabel(c,f,{...L,S})}
 let cl=closure(b,t);bb.ao=cl.ao||[];
 raster(I,t,glassShade(bb,t),{...g,foot:1});
 if(b.neck){let N=b.neck,r=at(t,t.r,(N.y0+N.y1)/2),k=1.35*S,arc=r*Math.PI,w=Math.max(30,Math.round(2*arc*k)),hh=Math.max(6,Math.round((N.y1-N.y0)*k)),c=canvas(w,hh),f=canvas(w,hh);N.draw(c.getContext('2d'),f.getContext('2d'),w,hh,2*arc,N.y1-N.y0);let l=makeLabel(c,f,{...N,half:180,S});
  let sub=solid(y=>at(t,t.r,y)+.12,N.y0,N.y1);raster(I,sub,(x,y,u,r,s,o)=>{let th=theta(u,1,1),m=1/Math.sqrt(1+s*s);o[0]=o[1]=o[2]=o[3]=0;l.over(th,x,y,Math.sin(th)*m,-s*m,Math.cos(th)*m,o)},g)}
 for(const p of cl.parts)raster(I,p.t,p.shade,{...g,...p.o,corner:1,flat:p.flat||1});
 let c=canvas(W,Hh),x=c.getContext('2d'),im=x.createImageData(W,Hh),d=im.data,p=I.px;
 for(let i=0;i<p.length;i+=4){let a=p[i+3];if(a<=0)continue;for(let k=0;k<3;k++)d[i+k]=ENC[Math.round(clamp(knee(p[i+k]/a),0,1)*4096)];d[i+3]=Math.round(a*255)}
 x.putImageData(im,0,0);cl.after&&cl.after(x,S,-I.X0,-I.Y0);return c}
const canvas=(w,h)=>{let c=document.createElement('canvas');c.width=w;c.height=h;return c};
// ---------- what closes the bottle
function closure(b,t){let c=b.cap||{},r=y=>at(t,t.r,y),k=c.kind;
 if(k=='foil'){let z=c.h,top=c.lift||0,f=y=>(y<.9?r(.9)-.9+Math.sqrt(Math.max(0,1-(1-(y+top)/.9)**2))*.9:r(y))+.32,p=solid(f,-top,z,.8);return{ao:[z],parts:[{t:p,shade:skin(c.col,{metal:c.metal??.45,rough:c.rough??13,rings:c.rings||[16],bottom:z,crumple:c.crumple??.6,band:c.band&&[z-c.band[0],z-c.band[1],c.band[2]]})}]}}
 if(k=='crown'){let n=r(3),p=solid(pchip([[-3.4,1],[-3.3,n*.55],[-2.7,n*.86],[-1.7,n+.1],[0,n+.75],[2.2,n+1.3],[3.2,n+1.55]]),-3.4,3.1,.5);
  return{ao:[3.1],parts:[{t:p,shade:skin(c.col,{metal:.62,rough:8,flutes:y=>y<-1.9?0:.42*ss(-1.9,.8,y)}),o:{flute:(u,y)=>y<0?0:.022*Math.sin(Math.asin(clamp(u,-1,1))*21)*ss(0,3,y)}}]}}
 if(k=='stopper'){let n=r(2),w=n+(c.wide??3.2),hh=c.h??15,p=solid(pchip([[-hh-1.5,w-1.6],[-hh-1.2,w-.7],[-hh-.2,w],[-2.6,w],[-1.6,w-.3],[-1.5,w-.8]]),-hh-1.5,-1.5,.4),q=solid(()=>n-1.2,-1.6,4,.3);
  return{ao:[],parts:[{t:q,shade:skin('#c39a6b',{metal:0,rough:30,tex:corkTex})},{t:p,shade:skin(c.col,{metal:c.metal??0,rough:c.rough??24,tex:c.wood?woodTex:null})}]}}
 if(k=='cage'){let n=r(3),cork=solid(pchip([[-19,n-2.2],[-18.4,n-.4],[-15,n+1.3],[-9,n+1.5],[-3,n-.8],[0,n-1.2]]),-19,.6,.6),cap=solid(pchip([[-20.2,2],[-20,n-3.4],[-19.4,n-1.6],[-18.6,n-1.1]]),-20.2,-18.6,.4);
  return{ao:[],parts:[{t:cork,shade:skin('#c99d6c',{metal:0,rough:30,tex:corkTex})},{t:cap,shade:skin(c.col,{metal:.6,rough:9})}],after:wire(n,r)}}
 if(k=='cap'){let z=c.h,w=c.wide??.9,n=r(3),lo=c.lift??1.5,p=solid(y=>y<-lo+.9?n+w-.9+.9*Math.sqrt(Math.max(0,1-(1-(y+lo)/.9)**2)):Math.max(n,r(y))+w,-lo,z,.5);return{ao:[z],parts:[{t:p,shade:skin(c.col,{metal:c.metal??.35,rough:c.rough??7,rings:c.rings||[z-4],bottom:z,crumple:0,band:c.band&&[z-c.band[0],z-c.band[1],c.band[2]]})}]}}
 return{parts:[]}}
const wire=(n,r)=>(x,S,ox,oy)=>{x.save();x.scale(S,S);x.translate(ox,oy);x.lineCap='round';let line=(p,w)=>{for(const[c,l,d]of[['#2b2114aa',w*1.7,.25],['#b99a55',w,0],['#fff3c9',w*.35,-.18]]){x.beginPath();x.strokeStyle=c;x.lineWidth=l;p(d);x.stroke()}};
 for(const s of[-.96,-.42,.42,.96])line(d=>{x.moveTo(s*(n-2.4)+d,-18.6);x.bezierCurveTo(s*(n+2.2)+d,-15,s*(n+2.4)+d,-7,s*(n+.6)+d,7)},.75);
 line(d=>{x.moveTo(-n-.9,6.4+d);x.quadraticCurveTo(0,7.6+d,n+.9,6.4+d)},.8);line(d=>{x.ellipse(2.4+d,10.6,1.5,3,.1,0,7)},.7);x.restore()};
