// Operator-only encrypted backup. No credentials are printed or written to the archive.
import {mkdtemp,writeFile,readFile,mkdir,rm,chmod} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join,isAbsolute} from 'node:path';
import {spawn} from 'node:child_process';
import {createHash} from 'node:crypto';
const required=['DATABASE_URL','SUPABASE_URL','SUPABASE_SERVICE_ROLE_KEY','BACKUP_AGE_RECIPIENT','BACKUP_DESTINATION'];
for(const name of required)if(!process.env[name])throw Error(`Missing ${name}`);
if(!isAbsolute(process.env.BACKUP_DESTINATION))throw Error('BACKUP_DESTINATION must be absolute.');
function run(command,args,env=process.env){return new Promise((resolve,reject)=>{const child=spawn(command,args,{env,stdio:['ignore','ignore','pipe']});child.stderr.resume();child.on('error',()=>reject(Error(`${command} could not start`)));child.on('exit',code=>code===0?resolve():reject(Error(`${command} failed (${code}); inspect configuration without logging credentials.`)));});}
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
const directory=await mkdtemp(join(tmpdir(),'falimees-backup-'));await chmod(directory,0o700);
const destination=process.env.BACKUP_DESTINATION;await mkdir(destination,{recursive:true,mode:0o700});
const output=join(destination,`falimees-${new Date().toISOString().replaceAll(':','-')}.tar.age`);
try{
 const url=new URL(process.env.DATABASE_URL);
 await run('pg_dump',['--format=custom','--no-owner','--no-acl','--file',join(directory,'database.dump')],{...process.env,PGHOST:url.hostname,PGPORT:url.port||'5432',PGDATABASE:decodeURIComponent(url.pathname.slice(1)),PGUSER:decodeURIComponent(url.username),PGPASSWORD:decodeURIComponent(url.password),PGSSLMODE:url.searchParams.get('sslmode')||'require'});
 const headers={apikey:process.env.SUPABASE_SERVICE_ROLE_KEY,Authorization:`Bearer ${process.env.SUPABASE_SERVICE_ROLE_KEY}`};
 const root=process.env.SUPABASE_URL.replace(/\/$/,'');
 async function all(table,query){const rows=[];for(let offset=0;;offset+=500){const response=await fetch(`${root}/rest/v1/${table}?${query}&limit=500&offset=${offset}`,{headers});if(!response.ok)throw Error(`Could not read backup ${table} metadata`);const page=await response.json();rows.push(...page);if(page.length<500)return rows;}}
 const objects=await all('attachments','select=id,object_path,status&status=eq.complete&order=id');
 const deletions=await all('deletion_manifest','select=*&order=id');
 const suppressed=new Set(deletions.filter(x=>x.kind==='attachment').map(x=>x.subject_id));
 const files=[];await mkdir(join(directory,'media'),{mode:0o700});
 for(const object of objects){if(suppressed.has(object.id))continue;if(!/^[0-9a-f-]{36}$/.test(object.id))throw Error('Invalid attachment identifier');
  const response=await fetch(`${root}/storage/v1/object/private-media/${object.object_path.split('/').map(encodeURIComponent).join('/')}`,{headers});if(!response.ok)throw Error('A referenced object could not be backed up; retry during a quiet window.');
  const bytes=Buffer.from(await response.arrayBuffer());const name=`media/${object.id}.jpg`;await writeFile(join(directory,name),bytes,{mode:0o600});files.push({file:name,object_path:object.object_path,sha256:hash(bytes)});
 }
 await writeFile(join(directory,'deletion_manifest.json'),JSON.stringify(deletions),{mode:0o600});
 await writeFile(join(directory,'backup.json'),JSON.stringify({created_at:new Date().toISOString(),database_sha256:hash(await readFile(join(directory,'database.dump'))),files},null,2),{mode:0o600});
 const archive=join(directory,'backup.tar');await run('tar',['-cf',archive,'-C',directory,'database.dump','backup.json','deletion_manifest.json','media']);
 await run('age',['-r',process.env.BACKUP_AGE_RECIPIENT,'-o',output,archive]);await chmod(output,0o600);
 console.log(`Encrypted backup created: ${output}. ${files.length} private objects. Restore rehearsal remains required.`);
}catch(error){await rm(output,{force:true});throw error;}finally{await rm(directory,{recursive:true,force:true});}
