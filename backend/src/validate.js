// Pure validation + business rules (unit-tested). The database re-checks all of this.
export class ValidationError extends Error { constructor(m){super(m);this.status=400} }
export const money=(v,name='amount')=>{
  const n=typeof v==='string'&&/^\d+(\.\d{1,2})?$/.test(v.trim())?Number(v):v;
  if(typeof n!=='number'||!Number.isFinite(n)||n<=0||n>1e9||Math.round(n*100)!==n*100&&Math.abs(Math.round(n*100)-n*100)>1e-6)
    throw new ValidationError(`${name} must be a positive amount with at most 2 decimals`);
  return Math.round(n*100)/100};
export const int=(v,name,max=1e6)=>{const n=Number(v);if(!Number.isInteger(n)||n<1||n>max)throw new ValidationError(`${name} must be a whole number between 1 and ${max}`);return n};
export const text=(v,name,{min=1,max=2000}={})=>{if(typeof v!=='string'||v.trim().length<min||v.length>max)throw new ValidationError(`${name} is required (${min}-${max} characters)`);return v.trim()};
export const currency=v=>{if(typeof v!=='string'||!/^[A-Z]{3}$/.test(v))throw new ValidationError('currency must be a 3-letter code');return v};
export const uuid=(v,name='id')=>{if(typeof v!=='string'||!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(v))throw new ValidationError(`${name} must be a valid id`);return v};
export const pick=(o,keys)=>Object.fromEntries(keys.filter(k=>o&&k in o).map(k=>[k,o[k]]));

export const TASK_EDGES={client:[['draft','assigned'],['draft','cancelled'],['assigned','cancelled'],['in_progress','cancelled'],['submitted','approved'],['submitted','revision_requested'],['revision_requested','cancelled']],
  contractor:[['assigned','in_progress'],['in_progress','submitted'],['revision_requested','in_progress']]};
export const canMoveTask=(role,from,to)=>(TASK_EDGES[role]||[]).some(([a,b])=>a===from&&b===to); // 'paid' is never user-reachable
export const ORDER_EDGES=[['pending_approval','approved'],['pending_approval','rejected'],['pending_approval','cancelled'],['approved','payment_pending'],['approved','cancelled'],['payment_pending','paid'],['payment_pending','failed'],['payment_pending','cancelled'],['failed','payment_pending']];
export const canMoveOrder=(from,to)=>ORDER_EDGES.some(([a,b])=>a===from&&b===to);

export const SETTINGS_FIELDS=['currency','per_payment_limit','monthly_limit','require_approval','notifications','agent_prefs'];
export function settingsPatch(body){
  const p=pick(body,SETTINGS_FIELDS);
  if('currency' in p)p.currency=currency(p.currency);
  for(const k of ['per_payment_limit','monthly_limit'])if(k in p){const n=Number(p[k]);if(!Number.isFinite(n)||n<0||n>1e9)throw new ValidationError(`${k} must be 0 or more`);p[k]=Math.round(n*100)/100}
  if('require_approval' in p&&typeof p.require_approval!=='boolean')throw new ValidationError('require_approval must be true/false');
  if(!Object.keys(p).length)throw new ValidationError('nothing to update');
  return p}
export function checkSpend(amount,settings,currencyCode){
  if(currencyCode!==settings.currency)throw new ValidationError('currency is not allowed by your settings');
  if(amount>Number(settings.per_payment_limit))throw new ValidationError('amount exceeds your per-payment spending limit');
  return true}
export const withinLimits=(role,unit,limit)=>role==='buyer'?unit<=limit:unit>=limit;
