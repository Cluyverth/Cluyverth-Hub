import { createHash } from 'node:crypto';
import { readFile, readdir } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const dist = resolve(process.argv[2] ?? 'dist');
const hashes = new Set();

for (const entry of await readdir(dist, { recursive: true, withFileTypes: true })) {
  if (!entry.isFile() || !entry.name.endsWith('.html')) continue;
  const path = join(entry.parentPath, entry.name);
  const html = (await readFile(path, 'utf8')).replace(/\r\n?/g, '\n');
  const scripts = [...html.matchAll(/<script data-theme-bootstrap(?:="")?>([\s\S]*?)<\/script>/g)];
  if (scripts.length !== 1) {
    throw new Error(`Expected exactly one inline theme bootstrap in ${path}`);
  }
  hashes.add(createHash('sha256').update(scripts[0][1], 'utf8').digest('base64'));
}

if (hashes.size !== 1) {
  throw new Error('Expected one shared theme bootstrap hash across the built HTML pages');
}

console.log(`'sha256-${[...hashes][0]}'`);
