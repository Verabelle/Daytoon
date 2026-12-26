#!/usr/bin/env node
/**
 * Build the MoonBit application for the JavaScript target and stage the
 * generated ES module beside the static site in web/vendor/.
 *
 * Nothing in _build/ or web/vendor/ is committed: `npm run build` recreates it.
 */
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, copyFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const isWindows = process.platform === 'win32';
const moonExe = process.env.MOON_EXE || (isWindows
  ? path.join(homedir(), '.moon', 'bin', 'moon.exe')
  : path.join(homedir(), '.moon', 'bin', 'moon'));

if (!existsSync(moonExe)) {
  console.error('MoonBit CLI was not found at ' + moonExe);
  console.error('Install it from https://www.moonbitlang.com/download/ and try again.');
  process.exit(1);
}

const result = spawnSync(moonExe, ['build', 'app', '--target', 'js', '--release'], {
  cwd: root,
  stdio: 'inherit',
});
if (result.status !== 0) process.exit(result.status ?? 1);

const candidates = [
  path.join(root, '_build', 'js', 'release', 'build', 'app', 'app.js'),
  path.join(root, '_build', 'js', 'release', 'build', 'app.js'),
];
const artifact = candidates.find((file) => existsSync(file));
if (!artifact) {
  console.error('The MoonBit build succeeded, but the app.js artifact was not found.');
  console.error('Looked in: ' + candidates.join(', '));
  process.exit(1);
}

const vendor = path.join(root, 'web', 'vendor');
mkdirSync(vendor, { recursive: true });
copyFileSync(artifact, path.join(vendor, 'daytoon.js'));
const kb = Math.round(statSync(artifact).size / 1024);
console.log(`Daytoon · MoonBit → JS ready (${kb} KB) · web/vendor/daytoon.js`);

