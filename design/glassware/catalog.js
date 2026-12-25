// absorption per millimetre, red green blue
const GLASS={green:[.415,.27,.70],darkgreen:[.60,.36,.74],leaf:[.235,.225,.66],brown:[.27,.44,1.1],amber:[.105,.255,.95],clear:[.0022,.0010,.0016],pink:[.0022,.0010,.0016],gold:[.0022,.0010,.0016],teal:[.42,.125,.135],blue:[.72,.40,.20],smoke:[.40,.27,.19]};
const LIQ={red:[.045,.24,.18],white:[.0010,.0024,.0105],rose:[.0010,.0108,.0135],sweet:[.0016,.0085,.040],jaune:[.0018,.0075,.034],whisky:[.0030,.0165,.066],cognac:[.0036,.0225,.085],armagnac:[.0075,.044,.16],rum:[.0045,.0230,.085],liqueur:[.019,.0118,.056],water:[.0004,.0001,.0002],beer:[.0018,.0065,.030],amberbeer:[.0045,.0135,.055],stout:[.09,.2,.3],cider:[.0016,.0075,.034],other:[.003,.004,.006]};

const FACE='Baskerville,"Libre Baskerville",Georgia,serif';
const E={mill:'M6 3l12 12M18 3L6 15M12 9l-3.5 10M12 9l3.5 10M12 11v8M4 19.5h16',sun:'M12 7.5a4.5 4.5 0 1 0 .01 0M12 1.5v3M12 19.5v3M1.5 12h3M19.5 12h3M4.6 4.6l2 2M17.4 17.4l2 2M4.6 19.4l2-2M17.4 6.6l2-2',
 hop:'M12 2v3M12 5c5 2 6 6 5 10-1 3-3 5-5 6-2-1-4-3-5-6-1-4 0-8 5-10M7.5 10l4.5 3 4.5-3M7 14l5 3.5L17 14',wheat:'M12 3v18M12 8c-3 0-4-2-4-4M12 8c3 0 4-2 4-4M12 12.5c-3 0-4.5-2-4.5-4M12 12.5c3 0 4.5-2 4.5-4M12 17c-3 0-5-2-5-4M12 17c3 0 5-2 5-4',
 waves:'M3 8c3-3 6-3 9 0s6 3 9 0M3 13c3-3 6-3 9 0s6 3 9 0M3 18c3-3 6-3 9 0s6 3 9 0',peaks:'M2 19L9 7l4 6 2.5-3.5L22 19zM7 10.5l2 1.5 2-1.5',flax:'M12 22V11M12 11c-4 0-5-3-4.5-6 3 0 4.5 2 4.5 6zM12 11c4 0 5-3 4.5-6-3 0-4.5 2-4.5 6zM12 18c-2 0-4-1-5-3M12 18c2 0 4-1 5-3',
 crown:'M4 16L3 6l5 5 4-7 4 7 5-5-1 10zM5 20h14',star:'M12 3l2.200 6.800L21 12l-6.800 2.200L12 21l-2.200-6.800L3 12l6.800-2.200z',apple:'M12 8c-2-2-7-2-7 4 0 5 4 9 7 7.5C15 21 19 17 19 12c0-6-5-6-7-4zM12 8c0-3 1-4 3-5'};
const GOLD='#d8ab5c';
function emblem(c,n,x,y,s,col){if(!E[n])return;c.save();c.translate(x-s/2,y-s/2);c.scale(s/24,s/24);let p=new Path2D(E[n]);c.lineWidth=1.8;c.lineCap=c.lineJoin='round';c.strokeStyle=c.fillStyle=col;n=='star'?c.fill(p):c.stroke(p);c.restore()}
function setNames(c,s,x,a,b,max,col,size){s=s.toUpperCase();let z=size*1.04,L,wide;const cut=()=>{c.font=`600 ${z}px ${FACE}`;let o=[''];for(const w of s.split(' ')){let t=(o.at(-1)+' '+w).trim();c.measureText(t).width>max&&o.at(-1)?o.push(w):o[o.length-1]=t}return o};
 do{z*=.965;L=cut();wide=Math.max(...L.map(l=>c.measureText(l).width))}while(z>size*.28&&(wide>max||L.length*z*1.06>b-a||(L.length>1&&z>size*.8)));
 let y=(a+b)/2-(L.length-1)*z*.53+z*.34;c.fillStyle=col;c.textAlign='center';L.forEach((l,i)=>c.fillText(l,x,y+i*z*1.06,max))}
// the drinks' labels, as the app composes them: rules and frames in gold leaf, emblem, name, kind
const drinkLabel=(d,name,vis)=>(c,f,w,h,mw,mh)=>{let k=w/mw,X=w/2,VW=vis*k,sh=d.shapeLabel,g=f||c,p=new Path2D;
 if(sh=='oval')p.ellipse(X,h/2,w/2,h/2,0,0,7);else if(sh=='lozenge'){let a=w*.055,q=h*.1;p.moveTo(X-a,0);p.lineTo(X+a,0);p.quadraticCurveTo(w*.8,h*.1,w,h/2-q);p.lineTo(w,h/2+q);p.quadraticCurveTo(w*.8,h*.9,X+a,h);p.lineTo(X-a,h);p.quadraticCurveTo(w*.2,h*.9,0,h/2+q);p.lineTo(0,h/2-q);p.quadraticCurveTo(w*.2,h*.1,X-a,0)}else p.roundRect(0,0,w,h,d.full?0:.8*k);
 c.fillStyle=d.paper;c.fill(p);c.save();c.clip(p);g.strokeStyle=c.strokeStyle=GOLD;
 const stroke=(P,l,T)=>{for(const z of g===c?[c]:[c,g]){z.save();T&&T(z);z.lineWidth=l;z.strokeStyle=GOLD;z.stroke(P);z.restore()}};
 if(sh)for(const[q,l]of[[.91,.55],[.87,.22]])stroke(p,l*k/q,z=>{z.translate(X,h/2);z.scale(q,q);z.translate(-X,-h/2)});
 else if(d.full)for(const[y,l]of[[2.6,.75],[4,.25],[mh-2.6,.75],[mh-4,.25]]){let q=new Path2D;q.moveTo(0,y*k);q.lineTo(w,y*k);stroke(q,l*k)}
 else for(const[i,l]of[[2.2,.55],[3.3,.22]]){let q=new Path2D;q.roundRect(i*k,i*k,w-2*i*k,h-2*i*k,.5*k);stroke(q,l*k)}
 let sake=d.kind=='Saké',has=E[d.em],es=Math.min(h*.17,VW*.2),ey=h*(sh?.235:.205),ky=h*(sh?.815:.885);
 if(sake){c.font=`600 ${h*.3}px "Hiragino Mincho ProN","Yu Mincho",serif`;c.fillStyle=d.ink;c.textAlign='center';c.fillText('酒',X,h*.38);c.fillStyle='#b0281c';c.beginPath();c.roundRect(X+VW*.27,h*.85,VW*.12,VW*.12,k*.6);c.fill()}
 else if(has){emblem(c,d.em,X,ey,es,d.ink);let q=new Path2D;q.arc(X,ey,es*.86,0,7);stroke(q,.4*k)}
 let a=sake?h*.43:has?ey+es*.95:h*.14;setNames(c,name,X,a,ky-h*.12,VW*(sh=='lozenge'?.66:sh?.72:.8),d.ink,Math.min(h*.165,VW*.17));
 let q=new Path2D;q.moveTo(X-VW*.11,ky-h*.095);q.lineTo(X+VW*.11,ky-h*.095);stroke(q,.35*k);
 let z=Math.min(h*.075,VW*.085);c.font=`600 ${z}px ${FACE}`;c.letterSpacing=z*.14+'px';c.fillStyle=d.ink;c.textAlign='center';c.fillText(d.kind.toUpperCase(),X+z*.07,sh=='lozenge'?h*.8:ky,VW*(sh=='lozenge'?.46:.62));c.letterSpacing='0px';c.restore()};
const neckLabel=d=>(c,f,w,h,mw,mh)=>{let k=w/mw,X=w/2,p=new Path2D,e=h*.74;p.moveTo(0,0);p.lineTo(w,0);p.lineTo(w,e);p.lineTo(X+w*.17,e);p.lineTo(X,h);p.lineTo(X-w*.17,e);p.lineTo(0,e);p.closePath();c.fillStyle=d.paper;c.fill(p);
 for(const z of[c,f]){z.strokeStyle=GOLD;z.lineWidth=.5*k;z.beginPath();z.moveTo(0,1.6*k);z.lineTo(w,1.6*k);z.moveTo(0,e-1.6*k);z.lineTo(X-w*.165,e-1.6*k);z.lineTo(X,h-2.2*k);z.lineTo(X+w*.165,e-1.6*k);z.lineTo(w,e-1.6*k);z.stroke()}emblem(c,d.em,X,h*.43,Math.min(h*.36,w*.16),d.ink)};
// shape, glass, liquid, size, label's share of the height, share of the width (none = goes round), closure
const crown=c=>({kind:'crown',col:c}),foil=(h,c,o={})=>({kind:'foil',h,col:c,metal:.35,rings:[13],band:[2.2,.9,'#c99a45'],...o});
const DR={
 'beer-blonde':['Blonde',{shape:'longneck',size:284,glass:'brown',liquid:'beer',level:46},[.56,.9],0,[.13,.29],crown('#c9a044'),'#f6e7c0','#712606','mill',['Moulin d’Or','Brasserie du Moulin Blanc'],0],
 'beer-ipa':['IPA',{shape:'longneck',size:284,glass:'brown',liquid:'amberbeer',level:46},[.56,.9],0,[.13,.29],crown('#c9a044'),'#1c4434','#efe39a','hop',['Haze','Imperial West Coast Pale'],0],
 'beer-pils':['Pils',{shape:'longneck',size:284,glass:'green',liquid:'beer',level:46},[.56,.9],0,[.13,.29],crown('#c9a044'),'#f7ecd0','#1d573f','wheat',['Prager','Budweiser Budvar Original'],0],
 'beer-amber':['Ambrée',{shape:'ale',size:262,glass:'amber',liquid:'amberbeer',level:44},[.5,.88],0,[.13,.29],crown('#c9a044'),'#8c2f1b','#ffe4aa','sun',['Soleil','Réserve du Soleil Couchant'],0],
 'beer-stout':['Stout',{shape:'ale',size:262,glass:'brown',liquid:'stout',level:44},[.5,.88],0,[.13,.29],crown('#26262a'),'#15191d','#f3dfae','waves',['Harbour','Harbour Export Oatmeal'],0],
 'beer-brune':['Brune',{shape:'steinie',size:226,glass:'brown',liquid:'stout',level:30},[.55,.9],0,[.17,.35],crown('#c9a044'),'#33221f','#ecc281','peaks',['Abbaye','Abbaye Notre-Dame du Mont'],0],
 'beer-blanche':['Blanche',{shape:'steinie',size:226,glass:'brown',liquid:'beer',level:30},[.55,.9],0,[.17,.35],crown('#7fa3c8'),'#e9eff5','#264773','flax',['Lin','Blanche du Champ de Lin'],0],
 'beer-triple':['Triple',{shape:'biere75',size:270,glass:'brown',liquid:'amberbeer',level:70,wide:0},[.5,.87],0,[.13,.27],{kind:'cage',col:'#c9a044'},'#38264e','#f5d58a','crown',['Couronne','Triple Couronne d’Abbaye'],0],
 'spirit-whisky':['Whisky',{shape:'fortysix',size:276,glass:'clear',liquid:'whisky',level:72,punt:16,base:9},[.47,.84],.86,0,foil(44,'#2a1a18'),'#efe1c2','#342524','star',['Ben Ruadh','Ben Ruadh Single Malt 16'],1],
 'spirit-cognac':['Cognac',{shape:'cognacaise',size:286,glass:'clear',liquid:'cognac',level:78,punt:20,base:7},[.52,.84],.9,0,foil(52,'#5e1c1a'),'#461518','#f0cd96','star',['Borderies','Grande Fine Champagne'],1],
 'spirit-armagnac':['Armagnac',{shape:'basquaise',size:252,glass:'clear',liquid:'armagnac',level:76,punt:0,base:7,flat:.5},[.47,.88],.64,0,foil(48,'#6b1d22'),'#f3e2c0','#522b19','star',['Ténarèze','Bas-Armagnac Hors d’Âge'],1,'lozenge'],
 'spirit-rum':['Rhum',{shape:'distiler',size:246,glass:'clear',liquid:'rum',level:66,punt:12,base:11},[.44,.88],.88,0,{kind:'stopper',col:'#8a5a30',wood:1},'#173f33','#f8dfa4','star',['Marigot','Vieux Rhum Agricole XO'],1],
 'spirit-gin':['Gin',{shape:'botanic',size:224,glass:'teal',liquid:'water',level:54,punt:16,base:8,see:.3},[.5,.88],.74,0,{kind:'stopper',col:'#a87446',wood:1},'#f2ebd6','#11483f','star',['Boréal','Boréal London Dry Gin'],1],
 'spirit-tequila':['Tequila',{shape:'qbic',size:232,glass:'clear',liquid:'white',level:62,punt:0,base:15,corner:.2,see:.62},[.42,.84],.78,0,{kind:'stopper',col:'#a87446',wood:1},'#eee6d2','#133c46','star',['Jimador','Reposado Cien por Ciento'],1],
 'spirit-vodka':['Vodka',{shape:'ariane2',size:288,glass:'clear',liquid:'water',level:80,punt:0,base:11,see:.84},[.42,.88],.84,0,foil(56,'#8ea8c8',{metal:.6}),'#c4d5ea','#203e70','star',['Neva','Neva Winter Wheat Original'],1],
 'spirit-liqueur':['Liqueur',{shape:'dojo',size:284,glass:'clear',liquid:'liqueur',level:72,punt:0,base:9},[.38,.86],.92,0,foil(54,'#1f4a33'),'#f3ead0','#234a33','star',['Verveine','Verveine des Volcans'],1],
 'spirit-eau-de-vie':['Eau-de-vie',{shape:'flute',size:288,glass:'clear',liquid:'water',level:78,punt:16,base:6,see:.84},[.66,.92],.86,0,foil(59,'#c9ad72',{metal:.6}),'#f6efdc','#3a4b1b','star',['Mirabelle','Vieille Mirabelle de Lorraine'],1],
 'spirit-other':['Spiritueux',{shape:'millesime',size:286,glass:'clear',liquid:'whisky',level:78,punt:20,base:7},[.5,.84],.86,0,foil(53,'#232126'),'#2b2528','#f1d096','star',['Réserve','Réserve de la Maison'],1],
 'sake':['Saké',{shape:'sake',size:284,glass:'blue',liquid:'water',level:42,punt:8,base:6},[.5,.92],.8,0,{kind:'cap',h:24,col:'#1f2a48',band:[2.4,1,'#c99a45']},'#fbf9ef','#24252a','none',['Dassai 45','Kubota Manju Junmai Daiginjo'],2],
 'cider':['Cidre',{shape:'champagne',size:288,glass:'green',liquid:'cider',level:95},[.6,.9],.84,0,{kind:'foil',h:112,col:'#bf9448',rings:[19,34],metal:.55,crumple:1},'#efe1bf','#3a2a17','apple',['Argelette','Cidre Fermier du Pays d’Auge'],2,'oval'],
 'other':['Autre',{shape:'bordeaux',size:286,glass:'smoke',liquid:'other',level:62},[.5,.86],.9,0,foil(54,'#8c9197',{metal:.6}),'#e9e7e1','#24252a','none',['Hydromel','Hydromel de Bruyère'],2]};
function drink(key,long){let[kind,b,lab,vis,neck,cap,paper,ink,em,names,fam,shapeLabel]=DR[key],H=SHAPES[b.shape].H,y0=lab[0]*H,y1=lab[1]*H,t=glassSolid(b.shape),r=at(t,t.r,(y0+y1)/2),d={kind,paper,ink,em,shapeLabel,full:!vis},flat=(b.corner<1||b.flat<1),half=vis?Math.asin(Math.min(.985,vis))*R2D:88,v=vis?(flat?2*r*vis:2*r*half*D2R):2*r*1.05;
 return{...b,glass:GLASS[b.glass],liquid:LIQ[b.liquid],cap,label:{y0,y1,half,foil:true,flatmm:flat?2*r*vis:0,draw:((globalThis.LABELS||{})[key]||drinkLabel)(d,names[long?1:0],v)},neck:neck?{y0:neck[0]*H,y1:neck[1]*H,draw:((globalThis.NECKS||{})[key]||neckLabel)(d)}:null}}
