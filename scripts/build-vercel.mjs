import { copyFile, mkdir, readdir, stat } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const web = resolve(root, 'apps/web');
const output = resolve(root, 'dist');
const files = ['index.html', 'styles.css', 'app.js', 'geography.js', 'geo-directory.json', 'phase1.js', 'phase1-actions.js', 'phase2.js', 'phase2-actions.js', 'phase3.js', 'phase3-actions.js', 'phase4.js', 'phase4-actions.js'];

// Never copy the repository, database, key material or uploaded documents.
await mkdir(output, { recursive: true });
for (const entry of await readdir(output)) {
  if (!files.includes(entry) || !(await stat(resolve(output, entry))).isFile()) {
    throw new Error(`Unexpected build output entry: ${entry}. Use a clean build directory.`);
  }
}
for (const file of files) await copyFile(resolve(web, file), resolve(output, file));
console.log(`GrantLattice hosted frontend: ${files.length} allowlisted assets in dist.`);
