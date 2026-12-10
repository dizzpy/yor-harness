import React, { useMemo, useState } from 'react';
import { Box, Text, useInput } from 'ink';
import { List, Spinner, theme, type ListItem } from '../components.js';
import { current, listModels, providers, type ProviderId } from '../lib/state.js';
import { yorh } from '../lib/run.js';

type Action =
  | { kind: 'provider'; id: ProviderId }
  | { kind: 'pick'; role: 'plan' | 'build' };

type Mode =
  | { m: 'menu' }
  | { m: 'loading' }
  | { m: 'filter'; role: 'plan' | 'build'; all: string[]; q: string }
  | { m: 'confirm'; label: string; args: string[] }
  | { m: 'running'; label: string }
  | { m: 'result'; ok: boolean; lines: string[] };

export function Models({ active, height, setCapture }: { active: boolean; height: number; setCapture: (on: boolean) => void }) {
  const [mode, setModeRaw] = useState<Mode>({ m: 'menu' });
  const [tick, setTick] = useState(0); // re-read config after a change
  const cur = useMemo(() => current(), [tick]);
  const provs = useMemo(() => providers(), []);

  const setMode = (next: Mode) => {
    setCapture(next.m !== 'menu' && next.m !== 'result');
    setModeRaw(next);
  };

  const apply = async (label: string, args: string[]) => {
    setMode({ m: 'running', label });
    const r = await yorh(['install', '--skip-skills', '--yes', ...args]);
    const lines = r.output
      .split('\n')
      .filter((l) => /^\s+[✓✗!]|^yorh:|^==> Provider/.test(l))
      .slice(-8);
    setTick((t) => t + 1);
    setMode({ m: 'result', ok: r.code === 0, lines });
  };

  const menu: ListItem<Action>[] = [
    ...provs.map((p) => ({
      key: p.id,
      label: `${cur.provider === p.id ? '●' : '○'} ${p.name}`,
      hint: `${p.note} · plan ${p.plan} · build ${p.build}`,
      value: { kind: 'provider', id: p.id } as Action,
    })),
    { key: 'plan', label: '✎ Pick the planning model…', hint: 'any model opencode knows', value: { kind: 'pick', role: 'plan' } },
    { key: 'build', label: '✎ Pick the building model…', hint: 'any model opencode knows', value: { kind: 'pick', role: 'build' } },
  ];

  const onMenu = async (it: ListItem<Action>) => {
    const a = it.value;
    if (a.kind === 'provider') {
      const p = provs.find((x) => x.id === a.id)!;
      setMode({ m: 'confirm', label: `Switch to ${p.name} (plan ${p.plan}, build ${p.build})?`, args: ['--provider', p.id] });
    } else {
      setMode({ m: 'loading' });
      const all = await listModels();
      setMode({ m: 'filter', role: a.role, all, q: '' });
    }
  };

  useInput(
    (input, key) => {
      if (mode.m === 'confirm') {
        if (input === 'y') void apply(mode.label, mode.args);
        else if (input === 'n' || key.escape) setMode({ m: 'menu' });
      } else if (mode.m === 'filter') {
        if (key.escape) setMode({ m: 'menu' });
        else if (key.backspace || key.delete) setModeRaw({ ...mode, q: mode.q.slice(0, -1) });
        else if (input && input.length === 1 && !key.ctrl && !key.meta && !key.return && input >= ' ')
          setModeRaw({ ...mode, q: mode.q + input });
      } else if (mode.m === 'result') {
        if (key.return || key.escape) setMode({ m: 'menu' });
      }
    },
    { isActive: active },
  );

  const header = (
    <Box flexDirection="column" marginBottom={1}>
      <Text>
        Provider <Text bold color={theme.accent}>{cur.provider}</Text>
        <Text color={theme.dim}>   yor-skill {cur.skillRef}</Text>
      </Text>
      <Text>
        Plan  (yor-plan) <Text bold>{cur.plan}</Text>
      </Text>
      <Text>
        Build (build)    <Text bold>{cur.build}</Text>
      </Text>
      {!cur.installed ? <Text color={theme.warn}>Yor is not installed in opencode yet: run yorh install</Text> : null}
    </Box>
  );

  if (mode.m === 'loading') return <Box flexDirection="column">{header}<Spinner label="Asking opencode for its model list…" /></Box>;
  if (mode.m === 'running') return <Box flexDirection="column">{header}<Spinner label={`Updating opencode.json: ${mode.label}`} /></Box>;
  if (mode.m === 'confirm')
    return (
      <Box flexDirection="column">
        {header}
        <Text bold>{mode.label}</Text>
        <Text color={theme.dim}>Updates ~/.config/opencode/opencode.json (the old file is backed up to ~/.yor/backups).</Text>
        <Text>
          <Text color={theme.accent}>y</Text> yes · <Text color={theme.accent}>n</Text> no
        </Text>
      </Box>
    );
  if (mode.m === 'result')
    return (
      <Box flexDirection="column">
        {header}
        <Text bold color={mode.ok ? theme.ok : theme.bad}>{mode.ok ? 'Done.' : 'Failed:'}</Text>
        {mode.lines.map((l, i) => (
          <Text key={i} wrap="truncate">{l}</Text>
        ))}
        <Text color={theme.dim}>enter to go back · restart opencode to use the new models</Text>
      </Box>
    );
  if (mode.m === 'filter') {
    const words = mode.q.toLowerCase().split(/\s+/).filter(Boolean);
    const items = mode.all
      .filter((m) => words.every((w) => m.toLowerCase().includes(w)))
      .map((m) => ({ key: m, label: m, value: m }));
    return (
      <Box flexDirection="column">
        {header}
        <Text>
          Pick the <Text bold>{mode.role === 'plan' ? 'planning' : 'building'}</Text> model · filter: <Text color={theme.accent}>{mode.q || '(type to filter, e.g. free)'}</Text>
          <Text color={theme.dim}>   ↑↓ enter · esc back</Text>
        </Text>
        <List
          items={items}
          height={Math.max(3, height - 8)}
          active={active}
          empty="no model matches"
          letterKeys={false}
          onSelect={(it) =>
            setMode({
              m: 'confirm',
              label: `Use ${it.value} for ${mode.role === 'plan' ? 'planning' : 'building'}?`,
              args: [mode.role === 'plan' ? '--plan-model' : '--build-model', it.value],
            })
          }
        />
      </Box>
    );
  }
  return (
    <Box flexDirection="column">
      {header}
      <List items={menu} height={Math.max(3, height - 6)} active={active} onSelect={(it) => void onMenu(it)} />
    </Box>
  );
}
