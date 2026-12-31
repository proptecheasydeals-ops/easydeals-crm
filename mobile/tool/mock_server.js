// Small stand-in for the CRM database, for testing the app without touching real data.
// Every filter and every saved column is checked against the real table columns.
// Usage: node tool/mock_server.js [port]   (also serves build/web, built with
//   flutter build web --no-web-resources-cdn --dart-define=SB_URL=http://localhost:8901 --dart-define=SB_KEY=test)
const http=require('http'),fs=require('fs'),path=require('path');
const PORT=+process.argv[2]||8900,WEB=path.join(__dirname,'../build/web');
const C=s=>Object.fromEntries(s.split(',').map(x=>x.split(':')));
const SCHEMA={
app_settings:C('k:text,v:jsonb'),areas:C('id:int8,name:text,norm:text,zone_id:int4,aliases:_text,status:text,merged_into:int8,suggested_zone:int4,note:text,requested_by:uuid,created_at:timestamptz,decided_by:uuid,decided_at:timestamptz'),
buyer_history:C('id:int8,buyer_id:int8,at:timestamptz,by_id:uuid,status:text,note:text'),
buyer_leads:C('id:int8,code:text,lead_date:date,property_id:text,source:text,listing_id:text,buyer_name:text,buyer_phone:text,requirement:text,status:text,last_fu:date,next_fu:date,visit_at:timestamptz,remarks:text,assigned_to:uuid,created_at:timestamptz,updated_at:timestamptz,buyer_phone2:text,assignees:_uuid'),
call_events:C('id:int8,at:timestamptz,user_id:uuid,phone:text,bucket:text,title:text,detail:text,missed:bool,called_back:bool'),
calls:C('id:int8,lead_id:int8,phone:text,by_id:uuid,duration_sec:int4,outcome:text,created_at:timestamptz'),
dc_help:C('id:int8,phone:text,who:text,link_id:int8,property_id:text,reason:text,note:text,created_at:timestamptz,done_at:timestamptz,done_by:uuid'),
device_calls:C('id:int8,lead_id:int8,by_id:uuid,phone:text,direction:text,duration_sec:int4,started_at:timestamptz,created_at:timestamptz'),
dup_requests:C('id:int8,phone10:text,orig_lead_id:int8,row:jsonb,reason:text,role:text,requested_by:uuid,requested_at:timestamptz,status:text,decided_by:uuid,decided_at:timestamptz,decision_note:text,new_lead_id:int8'),
lead_shares:C('lead_id:int8,user_id:uuid,by_id:uuid,at:timestamptz'),
leads:C('id:int8,name:text,phone:text,property:text,price:text,status:text,fe_id:uuid,tc_id:uuid,meeting_date:date,created_at:timestamptz,locality:text,bhk:text,sqft:int4,price_l:numeric,remarks:text,meet_at:timestamptz,att_at:timestamptz,deal_at:timestamptz,tc_at:timestamptz,follow_date:date,follow_time:time,meeting_time:time,address:text,zone_id:int4,area_id:int8,phone2:text,status_by:uuid,status_at:timestamptz,dup_of:int8,dup_reason:text'),
message_log:C('id:int8,phone:text,channel:text,direction:text,body:text,by_id:uuid,source:text,at:timestamptz'),
profiles:C('id:uuid,name:text,role:text'),
properties:C('id:text,owner_lead_id:text,owner_name:text,owner_phone:text,project:text,ptype:text,bhk:text,address:text,locality:text,city:text,sqft:numeric,price:numeric,status:text,date_added:date,remarks:text,id_99acres:text,id_magicbricks:text,id_housing:text,portal_status:text,tour_url:text,video_url:text,photos_url:text,reel_url:text,created_at:timestamptz,updated_at:timestamptz,intent:text,wing:text,flat_no:text,floor_no:text,total_floors:text,pincode:text,landmark:text,owner_phone2:text,owner_email:text,carpet:numeric,builtup:numeric,super_builtup:numeric,baths:text,balconies:text,furnishing:text,age_years:text,occupancy:text,available_from:text,final_price:numeric,rent:numeric,deposit:numeric,maintenance:numeric,plan:text,plan_amount:numeric,payment_mode:text,service_till:date,photos:_text,details:jsonb,created_by:uuid,source:text,zone_id:int4,area_id:int8,assignees:_uuid'),
team_access:C('user_id:uuid,props:bool,buy:bool'),zones:C('id:int4,name:text,sort:int4,active:bool')};
const U={admin:'00000000-0000-4000-8000-000000000001',tc:'00000000-0000-4000-8000-000000000002',tc2:'00000000-0000-4000-8000-000000000003',fe:'00000000-0000-4000-8000-000000000004',fe2:'00000000-0000-4000-8000-000000000005'};
const day=n=>{const d=new Date(Date.now()+n*864e5+5.5*36e5);return d.toISOString().slice(0,10)},ts=(n,h=0)=>new Date(Date.now()+n*864e5-h*36e5).toISOString();
let DB,LOG,FAIL;
function seed(){
 LOG=[];FAIL=null;
 const names=['Suresh Patil','Meena Kulkarni','Rahul Deshmukh','Anita Joshi','Vikas Shinde','Kavita More','Nitin Pawar','Sneha Gaikwad','Rajesh Kale','Pooja Bhosale'],soc=['Sample Heights','Test Residency','Demo Park','Example Greens','Trial Towers'],loc=['Wakad','Baner','Hinjewadi','Kharadi','Hadapsar'],sts=['new','callback','ringing','followup','prospect','meeting_assigned','meeting_done','online_meet_done','not_interested','deal_closed','not_available'];
 const leads=[];for(let i=1;i<=130;i++){const s=sts[i%11],fe=['meeting_assigned','meeting_done','deal_closed','online_meet_done','not_available'].includes(s)||i%7==0;
  leads.push({id:i,name:i==5?null:names[i%10]+(i>10?' '+i:''),phone:'90000'+String(i).padStart(5,'0'),phone2:i%9==0?'91111'+String(i).padStart(5,'0'):null,property:soc[i%5],locality:loc[i%5],bhk:(1+i%4)+' BHK',sqft:i%3?600+i*5:null,price:null,price_l:i%4?45+i:null,status:s,tc_id:i%13==0?null:(i%2?U.tc:U.tc2),fe_id:fe?(i%3?U.fe:U.fe2):null,
   meeting_date:s.includes('meet')?day(i%5-2):null,meeting_time:s=='meeting_assigned'?'11:30:00':null,follow_date:['followup','callback'].includes(s)?day(i%7-3):null,follow_time:s=='followup'?'16:00:00':null,remarks:i%2?'Owner asked to call in the evening.\nWants quick sale.':null,created_at:ts(-i/4),status_by:U.tc,status_at:ts(-1),dup_of:i==20?3:null,dup_reason:i==20?'Second flat':null,zone_id:1+i%2,area_id:null,address:null,meet_at:s=='meeting_assigned'?ts(0,1):null,att_at:s=='meeting_done'?ts(0,1):null,deal_at:s=='deal_closed'?ts(0,1):null,tc_at:null})}
 leads[50].phone=leads[8].phone;
 const properties=[];for(let i=1;i<=12;i++)properties.push({id:'ED-'+i,project:soc[i%5]+' '+i,owner_name:names[i%10],owner_phone:'92222'+String(i).padStart(5,'0'),owner_phone2:i==2?'9333300002':null,bhk:(1+i%4)+' BHK',ptype:'Flat',locality:loc[i%5],city:'Pune',sqft:700+i*10,price:5500000+i*900000,status:i==9?'Sold':'Active',intent:'Sale',plan:i==3?'Direct Connect':'Standard',portal_status:'99acres:Live|Housing:Live|Magicbricks:Pending',reel_url:i%2?'https://example.com/reel':null,tour_url:null,details:{},assignees:i%3==0?[U.tc]:i%3==1?[U.fe]:[],owner_lead_id:i==1?'9':null,address:'Flat 10'+i+', Pune'});
 const bs=['New','Contacted','Follow-up','Site Visit Scheduled','Site Visit Done','Not Interested','Deal Closed'];
 const buyer_leads=[];for(let i=1;i<=60;i++){const b=bs[i%7];buyer_leads.push({id:i,code:'L-'+String(i).padStart(4,'0'),lead_date:day(-i%20),property_id:i%15==0?null:'ED-'+(1+i%12),source:['99acres','Magicbricks','Housing.com'][i%3],buyer_name:i%8?'Buyer '+names[i%10]:null,buyer_phone:'94444'+String(i).padStart(5,'0'),requirement:i%2?'2 BHK for family, ready to move':null,status:b,last_fu:i%3?day(-2):null,next_fu:b=='Follow-up'?day(i%5-2):null,visit_at:b.startsWith('Site Visit S')?ts(i%4-1):null,remarks:i==4?'Matched buyer from old list':null,assignees:i%10==0?[]:i%2?[U.tc]:[U.fe],created_at:ts(-i)})}
 const calls=[],device_calls=[];for(let i=1;i<=40;i++){calls.push({id:i,lead_id:i,phone:leads[i-1].phone,by_id:i%2?U.tc:U.tc2,duration_sec:i*7%200,outcome:i%5?'Call Back':'Meeting Assigned',created_at:ts(0,i/6)});device_calls.push({id:i,lead_id:i,by_id:i%2?U.fe:U.tc,phone:leads[i-1].phone,direction:['in','out','missed','rejected'][i%4],duration_sec:i%4<2?i*9:0,started_at:ts(0,i/5),created_at:ts(0)})}
 DB={leads,properties,buyer_leads,calls,device_calls,
 profiles:[{id:U.admin,name:'Test Admin',role:'admin'},{id:U.tc,name:'Test Caller',role:'telecaller'},{id:U.tc2,name:'Second Caller',role:'telecaller'},{id:U.fe,name:'Test Field',role:'fe'},{id:U.fe2,name:'Second Field',role:'fe'}],
 team_access:[{user_id:U.tc,props:true,buy:true}],zones:[{id:1,name:'West',sort:1,active:true},{id:2,name:'East',sort:2,active:true}],
 areas:loc.map((n,i)=>({id:i+1,name:n,norm:n.toLowerCase().replace(/w/g,'v'),zone_id:i<3?1:2,aliases:[],status:'approved'})),app_settings:[{k:'zone_ui_team',v:true}],
 buyer_history:[{id:1,buyer_id:1,at:ts(-1),by_id:U.tc,status:'Contacted',note:'Spoke, wants weekend visit'}],
 call_events:[{id:1,at:ts(0,3),user_id:U.fe,phone:'9222200001',bucket:'paid_owner',title:'👑 Suresh Patil',detail:'ED-1 owner\nx',missed:true,called_back:false},{id:2,at:ts(0,4),user_id:U.fe,phone:'9000000007',bucket:'owner_lead',title:'📋 Somebody',detail:'',missed:false,called_back:false}],
 dc_help:[{id:1,phone:'9444400001',who:'buyer',reason:'message',note:'Buyer\nIs it available?',created_at:ts(0,2),done_at:null}],
 dup_requests:[{id:1,phone10:'9000000003',orig_lead_id:3,row:{name:'New Owner',property:'Other Park',bhk:'2 BHK'},reason:'Second flat of same owner',role:'telecaller',requested_by:U.tc,requested_at:ts(0,5),status:'pending'}],
 lead_shares:[{lead_id:4,user_id:U.tc,by_id:U.tc2,at:ts(-1)},{lead_id:6,user_id:U.fe,by_id:U.tc2,at:ts(-1)}],
 message_log:[{id:1,phone:'9000000001',channel:'wa',direction:'out',body:'Namaste',by_id:U.tc,source:'template',at:ts(-1)}]};
}
seed();
const err=(m,c=400)=>{const e=new Error(m);e.code=c;throw e};
const lit=v=>v.replace(/^"(.*)"$/,'$1');
const splitTop=s=>{const o=[];let d=0,q=0,c='';for(const ch of s){if(ch=='"')q=!q;if(!q&&(ch=='('||ch=='{'))d++;if(!q&&(ch==')'||ch=='}'))d--;if(ch==','&&!d&&!q){o.push(c);c=''}else c+=ch}o.push(c);return o};
const cmp=(a,b)=>{if(typeof a=='number')return a-Number(b);const x=/^\d{4}-\d\d-\d\dT/.test(a)?Date.parse(a):null,y=/^\d{4}-\d\d-\d\d/.test(b)?Date.parse(b):null;if(x!=null&&y!=null)return x-y;return a<b?-1:a>b?1:0};
function pred(tb,col,ex){
 const ty=SCHEMA[tb][col];if(!ty)err(`column ${tb}.${col} does not exist`);
 let neg=false;if(ex.startsWith('not.')){neg=true;ex=ex.slice(4)}
 const i=ex.indexOf('.'),op=ex.slice(0,i),v=ex.slice(i+1);
 if(['date','timestamptz'].includes(ty)&&['eq','lt','lte','gt','gte'].includes(op)&&isNaN(Date.parse(v)))err('invalid input syntax for '+ty+': '+v);
 if(/^int|numeric/.test(ty)&&['eq','lt','lte','gt','gte'].includes(op)&&isNaN(+v))err('invalid input syntax for number: '+v);
 if(ty=='uuid'&&op=='eq'&&!/^[0-9a-f-]{36}$/.test(v))err('invalid input syntax for type uuid: '+v);
 const f=r=>{const x=r[col];switch(op){
  case 'is':return v=='null'?x==null:String(x)==v;
  case 'eq':if(ty[0]=='_')return v=='{}'?!(x||[]).length:err('malformed array');return x!=null&&(ty=='bool'?String(x)==v:cmp(x,v)==0);
  case 'neq':return x!=null&&String(x)!=v;case 'lt':return x!=null&&cmp(x,v)<0;case 'lte':return x!=null&&cmp(x,v)<=0;case 'gt':return x!=null&&cmp(x,v)>0;case 'gte':return x!=null&&cmp(x,v)>=0;
  case 'in':return x!=null&&splitTop(v.slice(1,-1)).map(lit).includes(String(x));
  case 'cs':if(ty[0]!='_')err('cs on '+ty);return splitTop(v.slice(1,-1)).map(lit).every(y=>(x||[]).includes(y));
  case 'ilike':if(ty!='text')err('ilike on '+ty);return x!=null&&new RegExp('^'+v.replace(/[.*+?^${}()|[\]\\]/g,'\\$&').replace(/%|\\\*/g,'.*')+'$','is').test(x);
  default:err('operator '+op)}};
 return neg?r=>r[col]==null?false:!f(r):f}
const vis=(tb,uid)=>{const role=(DB.profiles.find(p=>p.id==uid)||{}).role;return r=>{if(role=='admin')return true;
 if(tb=='leads')return r.tc_id==uid&&role=='telecaller'||r.fe_id==uid&&role=='fe'||DB.lead_shares.some(s=>s.lead_id==r.id&&s.user_id==uid);
 if(tb=='buyer_leads')return (r.assignees||[]).includes(uid);if(tb=='call_events')return r.user_id==uid;if(['dc_help','dup_requests'].includes(tb))return false;if(tb=='team_access')return r.user_id==uid;return true}};
function check(tb,row){for(const k in row){const ty=SCHEMA[tb][k];if(!ty)err(`Could not find the '${k}' column of '${tb}' in the schema cache`);const v=row[k];if(v==null)continue;
 if(ty=='uuid'&&!/^[0-9a-f-]{36}$/.test(v))err('bad uuid '+v);if(/^int/.test(ty)&&!Number.isInteger(+v))err(`invalid input syntax for integer: "${v}" (${k})`);if(ty=='date'&&!/^\d{4}-\d\d-\d\d$/.test(v))err('bad date '+v);if(ty=='time'&&!/^\d\d:\d\d(:\d\d)?$/.test(v))err('bad time '+v);if(ty=='timestamptz'&&(isNaN(Date.parse(v))||!/Z|[+-]\d\d:?\d\d$/.test(v)))err('bad timestamp '+v)}}
const RPC={
 lead_counts:()=>{const m={};DB.leads.forEach(l=>{const k=[l.tc_id,l.fe_id,l.status].join('|');(m[k]=m[k]||{tc_id:l.tc_id,fe_id:l.fe_id,status:l.status,n:0}).n++});return Object.values(m)},
 kpi:(a)=>DB.profiles.filter(p=>p.role!='admin').map((p,i)=>({uid:p.id,name:p.name,role:p.role,calls:120+i*10,connected:70,talk:9000,meet_calls:4,active_days:5,given:200,owned:300,untouched:40,touched:150,meet:12,att:8,deal:3,pending:4,overdue:1,ni:5,fu:9})),
 filt_values:()=>({loc:[...new Set(DB.leads.map(l=>l.locality))],bhk:[...new Set(DB.leads.map(l=>l.bhk))]}),
 low_lead_alerts:(a,u)=>[{property_id:'ED-4',project:'Trial Towers 4',bhk:'1 BHK',locality:'Hadapsar',kind:'half',from_d:day(-15),to_d:day(0),n:3,target:7}],
 register_device:()=>'0123456789abcdef0123456789abcdef',
 call_missed:()=>null,
 caller_id:a=>{const l=DB.leads.filter(l=>l.phone==a.n);return l.length?{bucket:l[0].status=='Deal Closed'?'paid_owner':'owner_lead',items:l.map(l=>({title:l.name+' (owner)',detail:l.property+', '+l.status}))}:{bucket:'unknown',items:[]}},
 enq_counts:()=>{const m={};DB.buyer_leads.forEach(b=>{if(b.property_id)m[b.property_id]=(m[b.property_id]||0)+1});return Object.entries(m).map(([property_id,n])=>({property_id,n}))},
 prop_leads:a=>DB.buyer_leads.filter(b=>b.property_id==a.pid).map(({buyer_name,buyer_phone,lead_date,status})=>({buyer_name,buyer_phone,lead_date,status})),
 lookup_number:a=>DB.leads.filter(l=>l.phone==a.n||l.phone2==a.n).map(l=>({name:l.name,phone:l.phone,property:l.property,locality:l.locality,bhk:l.bhk,price:l.price,status:l.status,tc_name:(DB.profiles.find(p=>p.id==l.tc_id)||{}).name,fe_name:(DB.profiles.find(p=>p.id==l.fe_id)||{}).name,meeting_date:l.meeting_date,meeting_time:l.meeting_time})),
 transfer_lead:(a)=>{const l=DB.leads.find(l=>l.id==a.p_lead),p=DB.profiles.find(p=>p.id==a.p_to);if(!l||!p)err('no');l[p.role=='fe'?'fe_id':'tc_id']=p.id;return null},
 share_lead:(a,u)=>{DB.lead_shares.push({lead_id:a.p_lead,user_id:a.p_user,by_id:u,at:ts(0)});return null},unshare_lead:a=>{DB.lead_shares=DB.lead_shares.filter(s=>!(s.lead_id==a.p_lead&&s.user_id==a.p_user));return null},
 lead_handover:a=>{const l=DB.leads.find(l=>l.id==a.lid);l.fe_id=a.to_id;return null},area_request:a=>({id:77,name:a.t,status:'pending'}),
 request_dup:(a,u)=>{DB.dup_requests.push({id:99,phone10:a.p_row.phone,row:a.p_row,reason:a.p_reason,status:'pending',requested_by:u,requested_at:ts(0)});return 99},
 approve_dup:(a,u)=>{const x=DB.dup_requests.find(x=>x.id==a.p_id);x.status='approved';x.decided_by=u;x.decided_at=ts(0);return 1},reject_dup:(a,u)=>{const x=DB.dup_requests.find(x=>x.id==a.p_id);x.status='rejected';x.decided_by=u;x.decided_at=ts(0);x.decision_note=a.p_note;return null}};
const b64=o=>Buffer.from(JSON.stringify(o)).toString('base64url');
function session(uid,email){const exp=Math.floor(Date.now()/1e3)+3600;return {access_token:b64({alg:'HS256',typ:'JWT'})+'.'+b64({sub:uid,exp,role:'authenticated',email})+'.c2ln',token_type:'bearer',expires_in:3600,expires_at:exp,refresh_token:'r-'+uid+'-'+email,user:{id:uid,aud:'authenticated',role:'authenticated',email,app_metadata:{},user_metadata:{},created_at:ts(-99)}}}
const MIME={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json','.png':'image/png','.jpg':'image/jpeg','.otf':'font/otf','.ttf':'font/ttf'};
http.createServer((q,r)=>{let body='';q.on('data',d=>body+=d).on('end',()=>{
 const u=new URL(q.url,'http://x'),p=u.pathname,H={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':q.headers['access-control-request-headers']||'*','Access-Control-Allow-Methods':'*','Access-Control-Expose-Headers':'*'};
 const send=(c,o,h={})=>{r.writeHead(c,{...H,'Content-Type':'application/json',...h});r.end(q.method=='HEAD'||o===undefined?'':JSON.stringify(o))};
 if(q.method=='OPTIONS')return send(200);
 try{
  if(p=='/_log')return send(200,LOG);if(p=='/_seed'){seed();return send(200,1)}if(p=='/_db')return send(200,DB[u.searchParams.get('t')]);if(p=='/_fail'){FAIL=u.searchParams.get('m');return send(200,1)}
  if(p=='/_new'){DB.buyer_leads.push({id:900,code:'L-0900',buyer_name:'Fresh Buyer',buyer_phone:'9555500001',status:'New',assignees:[U[u.searchParams.get('u')]].filter(Boolean),property_id:'ED-1',source:'99acres',lead_date:day(0)});return send(200,1)}
  if(p.startsWith('/auth/v1/')){
   if(p.endsWith('/token')){const b=JSON.parse(body||'{}');if(b.refresh_token){const [,...x]=b.refresh_token.split('-');const e=x.pop();return send(200,session(x.join('-'),e))}
    const k=String(b.email).split('@')[0];if(!U[k]||b.password!='test')return send(400,{code:'invalid_credentials',error_code:'invalid_credentials',msg:'Invalid login credentials'});return send(200,session(U[k],b.email))}
   if(p.endsWith('/logout'))return send(204);return send(200,{})}
  if(p.startsWith('/rest/v1/')){
   const uid=JSON.parse(Buffer.from((q.headers.authorization||'').split('.')[1]||'','base64url').toString()||'{}').sub;if(!uid&&!/caller_id|call_missed/.test(q.url))err('JWT missing',401);
   if(FAIL&&q.method!='GET'&&q.method!='HEAD'&&!p.includes('/rpc/'))err(FAIL);
   const name=p.slice(9);
   if(name.startsWith('rpc/')){const f=RPC[name.slice(4)];const a=JSON.parse(body||'{}');LOG.push(['rpc',name.slice(4),a]);if(!f)err('no function '+name,404);const v=f(a,uid);return v==null?send(204):send(200,v)}
   const S=SCHEMA[name];if(!S)err('no table '+name,404);
   let sel=null,ord=[],lim=1000,off=0;const ps=[];
   for(const [k,v] of u.searchParams){if(k=='select')sel=v=='*'?null:v.split(',');else if(k=='order')ord=v.split(',').map(x=>x.split('.'));else if(k=='limit')lim=Math.min(1000,+v);else if(k=='offset')off=+v;else if(k=='columns'||k=='on_conflict');
    else if(k=='or'){const a=splitTop(v.slice(1,-1)).map(x=>{const i=x.indexOf('.');return pred(name,x.slice(0,i),x.slice(i+1))});ps.push(r=>a.some(f=>f(r)))}else ps.push(pred(name,k,v))}
   for(const c of [...(sel||[]),...ord.map(o=>o[0])])if(!S[c])err(`column ${name}.${c} does not exist`);
   const pf=q.headers.prefer||'';let rows;
   if(q.method=='POST'){const a=[].concat(JSON.parse(body));a.forEach(x=>check(name,x));LOG.push(['insert',name,a]);if(name=='leads'&&a.some(x=>DB.leads.some(l=>l.phone==x.phone)))err('Duplicate: this number is already in the CRM');rows=a.map(x=>{const y={...Object.fromEntries(Object.keys(S).map(k=>[k,null])),id:Math.max(0,...DB[name].map(z=>+z.id||0))+1,at:ts(0),created_at:ts(0),by_id:uid,...x};if(!S.at)delete y.at;if(!S.by_id)delete y.by_id;if(name=='buyer_leads')y.assignees=x.assignees||[];DB[name].push(y);return y});if(!pf.includes('return=representation'))return send(201)}
   else{rows=DB[name].filter(vis(name,uid)).filter(r=>ps.every(f=>f(r)));
    if(q.method=='PATCH'){const x=JSON.parse(body);check(name,x);if(!ps.length)err('UPDATE requires a WHERE clause');LOG.push(['update',name,x,u.search]);rows.forEach(r=>Object.assign(r,x));if(!pf.includes('return=representation'))return send(204)}
    else if(q.method=='DELETE')err('the app must never delete')}
   for(const [c,...o] of ord.reverse()){const d=o.includes('desc')?-1:1,nf=o.includes('nullsfirst')||(d<0&&!o.includes('nullslast'));rows=[...rows].sort((a,b)=>a[c]==null&&b[c]==null?0:a[c]==null?(nf?-1:1):b[c]==null?(nf?1:-1):d*cmp(a[c],b[c]))}
   const n=rows.length;rows=rows.slice(off,off+lim);if(sel)rows=rows.map(r=>Object.fromEntries(sel.map(c=>[c,r[c]])));
   const h={'Content-Range':`${rows.length?off+'-'+(off+rows.length-1):'*'}/${pf.includes('count=exact')?n:'*'}`};
   if((q.headers.accept||'').includes('pgrst.object')){if(rows.length!=1)return send(406,{code:'PGRST116',message:'JSON object requested, multiple (or no) rows returned',details:`The result contains ${rows.length} rows`});return send(200,rows[0],h)}
   return send(200,rows,h)}
  let f=path.join(WEB,p=='/'?'index.html':decodeURIComponent(p));if(!f.startsWith(WEB)||!fs.existsSync(f)||fs.statSync(f).isDirectory()){r.writeHead(404);return r.end()}
  r.writeHead(200,{'Content-Type':MIME[path.extname(f)]||'application/octet-stream'});if(f.endsWith('main.dart.js'))return r.end(fs.readFileSync(f,'utf8').replace(/localhost:8901/g,'localhost:'+PORT)); // several servers can share one build
  fs.createReadStream(f).pipe(r);
 }catch(e){LOG.push(['error',q.method,q.url,e.message]);send(e.code>=400?e.code:400,{code:'X',message:e.message,details:null,hint:null})}
})}).listen(PORT,()=>console.log('http://localhost:'+PORT));
