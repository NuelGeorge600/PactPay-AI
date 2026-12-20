import express from 'express';import cors from 'cors';import {createClient} from '@supabase/supabase-js';
import * as V from './validate.js';
const env=process.env;
const svc=()=>createClient(env.SUPABASE_URL,env.SUPABASE_SERVICE_ROLE_KEY,{auth:{persistSession:false}});
const userDb=t=>createClient(env.SUPABASE_URL,env.SUPABASE_ANON_KEY,{global:{headers:{Authorization:`Bearer ${t}`}},auth:{persistSession:false}});
const wrap=f=>(q,s,n)=>Promise.resolve(f(q,s,n)).catch(n);
const fail=(e)=>{if(e)throw Object.assign(new Error(e.message||'database error'),{status:/permission|policy|not allowed|admin only/i.test(e.message)?403:/not found/i.test(e.message)?404:400})};
const log=(S,uid,type,table,id,meta={})=>S.from('activity_log').insert({user_id:uid,event_type:type,ref_table:table,ref_id:id,meta});
export function makeApp(){
  const app=express(),S=svc();app.use(cors({origin:env.FRONTEND_ORIGIN}));app.use(express.json({limit:'100kb'}));
  app.get('/health',(q,s)=>s.json({ok:true}));
  // Every /api route requires a valid Supabase session; the user's own JWT is forwarded so RLS applies.
  app.use('/api',wrap(async(q,s,n)=>{const t=(q.get('authorization')||'').replace(/^Bearer /,'');if(!t)return s.status(401).json({error:'login required'});
    const {data,error}=await S.auth.getUser(t);if(error||!data?.user)return s.status(401).json({error:'invalid or expired session'});
    q.user=data.user;q.db=userDb(t);n()}));
  const A=app;
  A.get('/api/me',wrap(async(q,s)=>{const p=await q.db.from('profiles').select('id,full_name,email,phone,role,status').single(),t=await q.db.from('user_settings').select('*').single();fail(p.error||t.error);s.json({profile:p.data,settings:t.data})}));
  A.put('/api/settings',wrap(async(q,s)=>{const r=await q.db.from('user_settings').update(V.settingsPatch(q.body)).eq('user_id',q.user.id).select().single();fail(r.error);await log(S,q.user.id,'settings_changed','user_settings',null,{fields:Object.keys(q.body)});s.json(r.data)}));
  // Shopping
  A.post('/api/shopping/requests',wrap(async(q,s)=>{const query=V.text(q.body.query,'query'),budget=q.body.budget==null?null:V.money(q.body.budget,'budget'),gb=q.body.min_storage_gb?V.int(q.body.min_storage_gb,'min_storage_gb',4096):0;
    const pr=await q.db.from('products').select('id,name,price,specs');fail(pr.error);
    const recs=pr.data.filter(p=>(!budget||p.price<=budget)&&(p.specs.storage_gb||0)>=gb).sort((a,b)=>(b.specs.camera||0)-(a.specs.camera||0)).map(p=>p.id);
    const r=await q.db.from('shopping_requests').insert({user_id:q.user.id,query,budget,parsed:{min_storage_gb:gb},recommendations:recs}).select().single();fail(r.error);
    await log(S,q.user.id,'shopping_request','shopping_requests',r.data.id);s.status(201).json(r.data)}));
  A.get('/api/shopping/requests',wrap(async(q,s)=>{const r=await q.db.from('shopping_requests').select('*').order('created_at',{ascending:false});fail(r.error);s.json(r.data)}));
  A.post('/api/orders',wrap(async(q,s)=>{const items=Array.isArray(q.body.items)?q.body.items:[];if(!items.length||items.length>50)throw new V.ValidationError('items required');
    let sub=0;const rows=[];for(const it of items){const id=V.uuid(it.product_id,'product_id'),qty=V.int(it.qty,'qty',1000);
      const {data:p}=await S.from('products').select('id,name,price').eq('id',id).eq('active',true).single();if(!p)throw new V.ValidationError('unknown product');
      sub+=p.price*qty;rows.push({product_id:id,name:p.name,qty,unit_price:p.price})}   // prices come from the DB, never the browser
    sub=Math.round(sub*100)/100;const tax=Math.round(sub*8)/100;
    const {data:o,error}=await S.from('orders').insert({user_id:q.user.id,source:'shopping',subtotal:sub,tax,total:Math.round((sub+tax)*100)/100}).select().single();fail(error);
    const e2=(await S.from('order_items').insert(rows.map(r=>({...r,order_id:o.id})))).error;fail(e2);
    await log(S,q.user.id,'order_created','orders',o.id);s.status(201).json(o)}));
  A.get('/api/orders',wrap(async(q,s)=>{const r=await q.db.from('orders').select('*,order_items(*)').order('created_at',{ascending:false});fail(r.error);s.json(r.data)}));
  A.post('/api/orders/:id/decision',wrap(async(q,s)=>{const id=V.uuid(q.params.id),d=q.body.decision;if(!['approved','rejected'].includes(d))throw new V.ValidationError('decision must be approved or rejected');
    const {data:o}=await q.db.from('orders').select('*').eq('id',id).single();if(!o)throw Object.assign(new Error('not found'),{status:404});
    if(o.status!=='pending_approval')throw new V.ValidationError('order is not awaiting approval');
    if(d==='approved'){const {data:st}=await q.db.from('user_settings').select('*').single();V.checkSpend(Number(o.total),st,o.currency)}
    fail((await S.from('approvals').insert({user_id:q.user.id,subject_type:'order',subject_id:id,decision:d,amount:o.total})).error);
    fail((await S.from('orders').update({status:d}).eq('id',id).eq('user_id',q.user.id)).error);await log(S,q.user.id,'order_'+d,'orders',id);s.json({status:d})}));
  // Contractor tasks
  A.post('/api/tasks',wrap(async(q,s)=>{const b=q.body,row={client_id:q.user.id,title:V.text(b.title,'title',{max:200}),description:b.description?V.text(b.description,'description',{min:0,max:5000}):'',
      budget:V.money(b.budget,'budget'),currency:b.currency?V.currency(b.currency):'USD',deadline:b.deadline||null,deliverables:Array.isArray(b.deliverables)?b.deliverables.slice(0,30).map(x=>V.text(String(x),'deliverable',{max:200})):[]};
    const r=await q.db.from('tasks').insert(row).select().single();fail(r.error);await log(S,q.user.id,'task_created','tasks',r.data.id);s.status(201).json(r.data)}));
  A.get('/api/tasks',wrap(async(q,s)=>{const r=await q.db.from('tasks').select('*').order('created_at',{ascending:false});fail(r.error);s.json(r.data)}));
  A.post('/api/tasks/:id/assign',wrap(async(q,s)=>{const id=V.uuid(q.params.id),em=V.text(q.body.contractor_email,'contractor_email',{max:254}).toLowerCase();
    const {data:c}=await S.from('profiles').select('id').eq('email',em).maybeSingle();if(!c)throw Object.assign(new Error('contractor not found'),{status:404});
    const r=await q.db.from('tasks').update({contractor_id:c.id}).eq('id',id).select('id').single();fail(r.error);s.json({ok:true})}));
  A.post('/api/tasks/:id/transition',wrap(async(q,s)=>{const to=V.text(q.body.to,'to',{max:30});if(to==='paid')throw Object.assign(new Error('not allowed'),{status:403});
    fail((await q.db.rpc('transition_task',{p_task:V.uuid(q.params.id),p_to:to})).error);s.json({status:to})}));
  A.post('/api/tasks/:id/submissions',wrap(async(q,s)=>{const r=await q.db.from('task_submissions').insert({task_id:V.uuid(q.params.id),submitted_by:q.user.id,notes:V.text(q.body.notes,'notes',{max:5000}),deliverable_refs:[]}).select().single();fail(r.error);await log(S,q.user.id,'task_submission','task_submissions',r.data.id);s.status(201).json(r.data)}));
  A.post('/api/tasks/:id/revisions',wrap(async(q,s)=>{const r=await q.db.from('task_revisions').insert({task_id:V.uuid(q.params.id),requested_by:q.user.id,reason:V.text(q.body.reason,'reason',{max:2000})}).select().single();fail(r.error);s.status(201).json(r.data)}));
  // Negotiations: history is append-only; limits are enforced by DB triggers
  A.post('/api/negotiations',wrap(async(q,s)=>{const b=q.body,r=await q.db.rpc('create_negotiation',{p_item:V.text(b.item,'item',{max:200}),p_qty:V.int(b.quantity,'quantity'),p_buyer_max_unit:V.money(b.buyer_max_unit,'buyer_max_unit'),p_supplier_min_unit:V.money(b.supplier_min_unit,'supplier_min_unit'),p_delivery_days:V.int(b.delivery_days,'delivery_days',365)});fail(r.error);s.status(201).json({id:r.data})}));
  A.get('/api/negotiations',wrap(async(q,s)=>{const r=await q.db.from('negotiations').select('*').order('created_at',{ascending:false});fail(r.error);s.json(r.data)}));
  A.get('/api/negotiations/:id',wrap(async(q,s)=>{const id=V.uuid(q.params.id),n=await q.db.from('negotiations').select('*').eq('id',id).single(),o=await q.db.from('negotiation_offers').select('*').eq('negotiation_id',id).order('round').order('id'),a=await q.db.from('agreements').select('*').eq('negotiation_id',id).maybeSingle();fail(n.error||o.error||a.error);s.json({negotiation:n.data,offers:o.data,agreement:a.data})}));
  A.post('/api/negotiations/:id/offers',wrap(async(q,s)=>{const id=V.uuid(q.params.id),{data:n}=await q.db.from('negotiations').select('*').eq('id',id).single();if(!n)throw Object.assign(new Error('not found'),{status:404});
    const role=q.body.from_role;if(!['buyer','supplier'].includes(role))throw new V.ValidationError('from_role invalid');
    const mine=(role==='buyer'&&n.buyer_id===q.user.id)||(role==='supplier'&&n.supplier_id===q.user.id)||(role==='supplier'&&!n.supplier_id&&n.buyer_id===q.user.id); // simulated supplier agent: placeholder until AI stage
    if(!mine)throw Object.assign(new Error('not allowed'),{status:403});
    const r=await S.from('negotiation_offers').insert({negotiation_id:id,round:V.int(q.body.round,'round',50),from_role:role,unit_price:V.money(q.body.unit_price,'unit_price'),delivery_days:V.int(q.body.delivery_days,'delivery_days',365),message:q.body.message?V.text(q.body.message,'message',{max:500}):''}).select().single();
    fail(r.error);await log(S,q.user.id,'offer_'+role,'negotiation_offers',null,{negotiation:id});s.status(201).json(r.data)}));
  A.post('/api/negotiations/:id/agreement',wrap(async(q,s)=>{const id=V.uuid(q.params.id),{data:n}=await q.db.from('negotiations').select('*').eq('id',id).single();if(!n||n.buyer_id!==q.user.id)throw Object.assign(new Error('not allowed'),{status:403});
    const u=V.money(q.body.unit_price,'unit_price'),d=V.int(q.body.delivery_days,'delivery_days',365);
    const r=await S.from('agreements').insert({negotiation_id:id,quantity:n.quantity,unit_price:u,delivery_days:d,total:Math.round(u*n.quantity*100)/100}).select().single();fail(r.error);
    await S.from('negotiations').update({status:'agreed'}).eq('id',id);await log(S,q.user.id,'agreement_proposed','agreements',r.data.id);s.status(201).json(r.data)}));
  // Read-only user views. NO endpoint creates or completes payments yet (Stage 4/5: PayPal sandbox with server-side capture/verification).
  A.get('/api/payments',wrap(async(q,s)=>{const r=await q.db.from('payments').select('id,provider,amount,currency,status,order_id,task_id,agreement_id,created_at,completed_at').order('created_at',{ascending:false});fail(r.error);s.json(r.data)}));
  A.get('/api/activity',wrap(async(q,s)=>{const r=await q.db.from('activity_log').select('id,event_type,ref_table,ref_id,created_at').order('id',{ascending:false}).limit(100);fail(r.error);s.json(r.data)}));
  A.get('/api/admin/stats',wrap(async(q,s)=>{const d=q.query.days==null||q.query.days==='all'?null:V.int(q.query.days,'days',3650);const r=await q.db.rpc('admin_stats',{p_days:d});fail(r.error);s.json(r.data)}));
  app.use((e,q,s,n)=>{const st=e.status||500;if(st===500)console.error(e);s.status(st).json({error:st===500?'server error':e.message})});
  return app}
