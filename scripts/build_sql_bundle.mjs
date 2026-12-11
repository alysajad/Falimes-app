import {readFile,readdir,writeFile} from 'node:fs/promises';
const files=(await readdir('supabase/migrations')).filter(x=>x.endsWith('.sql')).sort();
const parts=await Promise.all(files.map(async f=>`-- Migration: ${f}\n${await readFile(`supabase/migrations/${f}`,'utf8')}`));
await writeFile('supabase/setup.sql','-- GENERATED first-install bundle. Prefer CLI migrations for tracked deployments.\nBEGIN;\n\n'+parts.join('\n\n')+'\nCOMMIT;\n');
console.log(`Bundled ${files.length} migrations.`);
