// Run yorh (or any command) without touching the terminal Ink owns.
import { spawn } from 'node:child_process';
import { YORH_BIN, YORH_ROOT } from './env.js';

export interface RunResult {
  code: number;
  output: string;
}

// onLine gets each output line as it arrives (for live progress).
export function run(cmd: string, args: string[], cwd?: string, onLine?: (line: string) => void): Promise<RunResult> {
  return new Promise((done) => {
    const child = spawn(cmd, args, {
      cwd,
      stdio: ['ignore', 'pipe', 'pipe'],
      env: { ...process.env, NO_COLOR: '1', YORH_ROOT },
    });
    let output = '';
    let partial = '';
    const take = (d: Buffer) => {
      const s = d.toString();
      output += s;
      if (!onLine) return;
      partial += s;
      const lines = partial.split('\n');
      partial = lines.pop() ?? '';
      lines.forEach((l) => onLine(l));
    };
    child.stdout.on('data', take);
    child.stderr.on('data', take);
    child.on('error', (e) => done({ code: 127, output: output + String(e) }));
    child.on('close', (code) => {
      if (onLine && partial) onLine(partial);
      done({ code: code ?? 1, output });
    });
  });
}

export const yorh = (args: string[], cwd?: string, onLine?: (line: string) => void) => run(YORH_BIN, args, cwd, onLine);
