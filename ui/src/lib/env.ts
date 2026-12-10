// Paths and pinned values, the same way bin/yorh and lib/common.sh compute them.
import { readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const HOME = process.env.HOME || homedir();
export const YOR_HOME = process.env.YOR_HOME || join(HOME, '.yor');
export const OC_DIR = join(process.env.XDG_CONFIG_HOME || join(HOME, '.config'), 'opencode');
// bin/yorh exports YORH_ROOT; fall back to ui/dist/../..
export const YORH_ROOT =
  process.env.YORH_ROOT || resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');
export const YORH_BIN = join(YORH_ROOT, 'bin', 'yorh');

export function readVersions(): Record<string, string> {
  const out: Record<string, string> = {};
  try {
    for (const line of readFileSync(join(YORH_ROOT, 'versions.env'), 'utf8').split('\n')) {
      const m = /^([A-Z_]+)=(.*)$/.exec(line.trim());
      if (m) out[m[1]!] = m[2]!;
    }
  } catch {
    /* missing versions.env: shown as unknown */
  }
  return out;
}

export function tilde(p: string): string {
  return p.startsWith(HOME) ? '~' + p.slice(HOME.length) : p;
}
