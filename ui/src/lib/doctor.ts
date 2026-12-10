// Parse `yorh doctor` output (NO_COLOR) into sections. The bash command stays the one source of truth.
export type Kind = 'ok' | 'bad' | 'warn' | 'info';

export interface Item {
  kind: Kind;
  text: string;
  detail: string[];
}

export interface Section {
  title: string;
  items: Item[];
}

export interface DoctorReport {
  sections: Section[];
  summary: string;
  failed: boolean;
}

export function parseDoctor(output: string, code: number): DoctorReport {
  const sections: Section[] = [];
  let summary = '';
  let cur: Section | undefined;
  let last: Item | undefined;

  for (const raw of output.split('\n')) {
    const line = raw.replace(/\s+$/, '');
    if (!line) continue;
    const head = /^==> (.*)$/.exec(line);
    if (head) {
      cur = { title: head[1]!, items: [] };
      sections.push(cur);
      last = undefined;
      continue;
    }
    const item = /^ {2}([✓✗!]) (.*)$/.exec(line);
    if (item && cur) {
      const kind: Kind = item[1] === '✓' ? 'ok' : item[1] === '✗' ? 'bad' : 'warn';
      last = { kind, text: item[2]!, detail: [] };
      cur.items.push(last);
      continue;
    }
    if (/^ {4,}/.test(line) && last) {
      last.detail.push(line.trim());
      continue;
    }
    if (/^(All good|\d+ problem)/.test(line)) {
      summary = line;
      continue;
    }
    if (cur) {
      last = { kind: 'info', text: line.trim(), detail: [] };
      cur.items.push(last);
    }
  }
  return { sections, summary, failed: code !== 0 };
}
