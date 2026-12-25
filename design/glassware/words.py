# words.py <out dir> [names...]: draws the papers of the drinks flat, 9 px per mm, in headless Chromium, without
# their words, and writes where the app puts them (words.json)
import sys, json, base64, glob, os, re, subprocess, tempfile
O = sys.argv[1]; only = sys.argv[2:]; R = os.path.dirname(os.path.abspath(__file__))+'/'; rd = lambda f: open(R+f).read(); os.makedirs(O, exist_ok=True)
new = rd('drinks.js').replace('const kindLine=','let kindLine=')+'''
;globalThis.WORDS={};globalThis.NOW='';
{const note=(role,cs,o)=>{(WORDS[NOW]??=[]).push({role,gilt:cs.length>1,...o})},W=c=>c[0].canvas.width,Hh=c=>c[0].canvas.height;
set=function(cs,text,X,a,b,max,{font=FACE,wt=600,col,size,track=0,upper=1,lead=1.06}){note('name',cs,{x:X/W(cs),from:a/Hh(cs),to:b/Hh(cs),width:max/W(cs),font:font,weight:wt,ink:col,size:size/Hh(cs),tracking:track,capitals:!!upper,leading:lead})};
kindLine=(cs,d,X,y,z,col,o={})=>note('kind',cs,{x:X/W(cs),y:y/Hh(cs),font:o.font||FACE,weight:o.wt||600,ink:col,size:z/Hh(cs),tracking:o.track??.2})}
DR['beer-other']=[...DR['beer-pils']];DR['beer-other'][0]='Biere';DR['beer-other'][1]=DR['beer-blonde'][1];DR['beer-other'][7]='#6a3d1c';LABELS['beer-other']=LABELS['beer-pils'];if(globalThis.NECKS&&NECKS['beer-pils'])NECKS['beer-other']=NECKS['beer-pils'];
'''
js = f'''const IMG={{}},META={{}};{rd('shapes.js')}\n{rd('engine.js')}\n{rd('catalog.js')}\n{new}
{{const only={json.dumps(only)};const put=(n,L,r)=>{{if(only.length&&!only.some(o=>n.startsWith(o)))return;let arc=L.flatmm?L.flatmm/2:r*(L.half||180)*D2R,k=9,w=Math.round(2*arc*k),h=Math.round((L.y1-L.y0)*k),c=canvas(w,h),f=canvas(w,h);L.draw(c.getContext('2d'),f.getContext('2d'),w,h,2*arc,L.y1-L.y0);
 for(const[z,s]of[[c,''],[f,'.foil']]){{let i=document.createElement('pre');i.id=n+s;i.textContent=z.toDataURL();document.body.append(i)}}}};
 const all=(n,b)=>{{NOW=n;let t=glassSolid(b.shape),m=l=>at(t,t.r,(l.y0+l.y1)/2);put(n,b.label,m(b.label));b.neck&&put(n.split('+')[0]+'.neck',b.neck,m(b.neck))}};
 try{{for(const k in DR){{all(k,drink(k));all(k+'+long',drink(k,1))}}let i=document.createElement('pre');i.id='WORDS';i.textContent=JSON.stringify(WORDS);document.body.append(i)}}catch(e){{let i=document.createElement('pre');i.id='ERR';i.textContent=e.stack;document.body.append(i)}}}}'''
f = tempfile.NamedTemporaryFile('w', suffix='.html', delete=False, dir=O); f.write('<meta charset=utf-8><body><script>'+js+'</script>'); f.close()
ch = glob.glob(os.path.expanduser('~/Library/Caches/ms-playwright/chromium_headless_shell-1248/*/chrome-headless-shell'))[0]
d = subprocess.run([ch, '--headless', '--no-sandbox', '--virtual-time-budget=40000', '--dump-dom', 'file://'+f.name], capture_output=True, text=True); open(O+'/log','w').write(d.stderr[-3000:]); d=d.stdout
n = 0
for k, v in re.findall(r'<pre id="([^"]+)">([^<]*)</pre>', d):
    if k == 'ERR': print(v); continue
    if k == 'WORDS': import html; open(f'{O}/words.json', 'w').write(html.unescape(v)); continue
    open(f'{O}/{k}.png', 'wb').write(base64.b64decode(v.split(',')[1])); n += 1
print(n, 'labels')
