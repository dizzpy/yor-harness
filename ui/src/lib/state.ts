// What Yor is set to right now: provider, models (as opencode will use them), projects, reports.
import { existsSync, readFileSync, readdirSync, readlinkSync, statSync, lstatSync } from 'node:fs';
import { join, relative } from 'node:path';
import { OC_DIR, YOR_HOME, readVersions } from './env.js';
import { run } from './run.js';

export type ProviderId = 'free' | 'openrouter' | 'deepseek';

export interface Provider {
  id: ProviderId;
  name: string;
  plan: string;
  build: string;
  note: string;
}

export function providers(): Provider[] {
  const v = readVersions();
  return [
    { id: 'free', name: 'OpenCode free models', plan: v.FREE_PLAN_MODEL ?? '?', build: v.FREE_BUILD_MODEL ?? '?', note: 'no key, for testing; may log prompts' },
    { id: 'openrouter', name: 'OpenRouter', plan: v.OPENROUTER_PLAN_MODEL ?? '?', build: v.OPENROUTER_BUILD_MODEL ?? '?', note: 'one key for many models' },
    { id: 'deepseek', name: 'DeepSeek', plan: v.DEEPSEEK_PLAN_MODEL ?? '?', build: v.DEEPSEEK_BUILD_MODEL ?? '?', note: 'direct API, cheapest at scale' },
  ];
}

function readText(p: string): string {
  try {
    return readFileSync(p, 'utf8');
  } catch {
    return '';
  }
}

export interface Current {
  provider: string;
  plan: string;
  build: string;
  skillRef: string;
  installed: boolean;
  configVersion: string; // yorh version that last wrote the config
}

export function current(): Current {
  const v = readVersions();
  const provider = readText(join(YOR_HOME, 'state', 'provider')).trim() || v.DEFAULT_PROVIDER || '?';
  let plan = '—';
  let build = '—';
  let installed = false;
  try {
    const cfg = JSON.parse(readText(join(OC_DIR, 'opencode.json')) || '{}');
    plan = cfg.agents?.['yor-plan']?.model ?? '—';
    build = cfg.agents?.build?.model ?? cfg.model ?? '—';
    installed = Boolean(cfg.agents?.['yor-plan']);
  } catch {
    /* JSONC or broken: doctor explains */
  }
  let configVersion = '';
  try {
    configVersion = JSON.parse(readText(join(YOR_HOME, 'state', 'install-manifest.json')) || '{}').yorh_version ?? '';
  } catch {
    /* no manifest */
  }
  return { provider, plan, build, skillRef: readText(join(YOR_HOME, 'state', 'yor-skill.ref')).trim() || '—', installed, configVersion };
}

let modelCache: string[] | undefined;
export async function listModels(): Promise<string[]> {
  if (modelCache) return modelCache;
  const r = await run('opencode', ['models']);
  modelCache = r.output
    .split('\n')
    .map((l) => l.trim())
    .filter((l) => /^[^\s/]+\/\S+$/.test(l));
  return modelCache;
}

export interface Project {
  slug: string;
  dir: string;
  repo: string;
  repoExists: boolean;
  linked: boolean;
  hasProfile: boolean;
  manual: string;
  reports: string[]; // paths relative to <dir>/reports
}

function walk(dir: string, base: string, out: string[]) {
  let names: string[] = [];
  try {
    names = readdirSync(dir).sort();
  } catch {
    return;
  }
  for (const n of names) {
    if (n.startsWith('.')) continue;
    const p = join(dir, n);
    if (statSync(p).isDirectory()) walk(p, base, out);
    else out.push(relative(base, p));
  }
}

export function projects(): Project[] {
  const root = join(YOR_HOME, 'projects');
  let slugs: string[] = [];
  try {
    slugs = readdirSync(root).filter((s) => !s.startsWith('.') && statSync(join(root, s)).isDirectory()).sort();
  } catch {
    return [];
  }
  return slugs.map((slug) => {
    const dir = join(root, slug);
    const repo = /^repo=(.*)$/m.exec(readText(join(dir, '.yorh-project')))?.[1] ?? '';
    const manual = join(dir, 'AGENTS.md');
    let linked = false;
    if (repo) {
      try {
        const link = join(repo, '.yor-agents.md');
        linked = lstatSync(link).isSymbolicLink() && readlinkSync(link) === manual;
      } catch {
        linked = false;
      }
    }
    const reports: string[] = [];
    walk(join(dir, 'reports'), join(dir, 'reports'), reports);
    return {
      slug,
      dir,
      repo,
      repoExists: Boolean(repo) && existsSync(repo),
      linked,
      hasProfile: existsSync(join(dir, 'project.yaml')),
      manual,
      reports,
    };
  });
}

export { readText };
