import {makeApp} from './app.js';
for(const k of ['SUPABASE_URL','SUPABASE_ANON_KEY','SUPABASE_SERVICE_ROLE_KEY'])if(!process.env[k]){console.error('Missing env var '+k+' (see .env.example)');process.exit(1)}
makeApp().listen(process.env.PORT||8787,()=>console.log('PactPay API listening'));
