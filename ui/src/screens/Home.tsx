import React, { useEffect, useMemo, useState } from 'react';
import { Box, Text } from 'ink';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { List, Spinner, theme, type ListItem } from '../components.js';
import { Logo, SmallLogo, Sky, TAGLINE } from '../art.js';
import { current, projects } from '../lib/state.js';
import { readVersions, tilde } from '../lib/env.js';
import { run } from '../lib/run.js';
import type { DoctorReport } from '../lib/doctor.js';

export type HomeAction =
  | { kind: 'tab'; tab: string }
  | { kind: 'exec'; cmd: string; args: string[]; label: string };

const TIPS = [
  'Plan on the stronger model: Tab to yor-plan, then /yor-dev <id> --plan-only.',
  'Yor never commits. It hands you ready-to-paste git commands.',
  'Free models are for testing the flow; switch to DeepSeek for real work.',
  'Edit a project manual in ~/.yor/projects/<slug>/AGENTS.md; every repo links to it.',
  'Every config change is backed up in ~/.yor/backups.',
  'Run yor setup any time to change models or sign in again.',
];

function useBranch(cwd: string) {
  const [branch, setBranch] = useState<string>();
  useEffect(() => {
    void run('git', ['rev-parse', '--abbrev-ref', 'HEAD'], cwd).then((r) => setBranch(r.code === 0 ? r.output.trim() : undefined));
  }, [cwd]);
  return branch;
}

function Panel({ title, children, width }: { title: string; children: React.ReactNode; width?: number | string }) {
  return (
    <Box flexDirection="column" borderStyle="round" borderColor="#4C3A78" paddingX={1} width={width} flexGrow={width ? 0 : 1}>
      <Text bold color={theme.accent}>{title}</Text>
      {children}
    </Box>
  );
}

export function Home({
  active,
  cols,
  height,
  doctor,
  doctorBusy,
  onAction,
}: {
  active: boolean;
  cols: number;
  height: number;
  doctor?: DoctorReport;
  doctorBusy: boolean;
  onAction: (a: HomeAction) => void;
}) {
  const cwd = process.cwd();
  const cur = useMemo(() => current(), []);
  const list = useMemo(() => projects(), []);
  const here = list.find((p) => p.repo === cwd);
  const isRepo = existsSync(join(cwd, '.git'));
  const branch = useBranch(cwd);
  const version = readVersions().YORH_VERSION ?? '?';
  const [tip, setTip] = useState(() => Math.floor(Math.random() * TIPS.length));
  useEffect(() => {
    const t = setInterval(() => setTip((n) => (n + 1) % TIPS.length), 8000);
    return () => clearInterval(t);
  }, []);

  const actions: ListItem<HomeAction>[] = [];
  if (isRepo && here) {
    actions.push({ key: 'oc', label: '▶ Start opencode here', hint: 'Tab to yor-plan to plan', value: { kind: 'exec', cmd: 'opencode', args: [], label: 'opencode' } });
  } else if (isRepo) {
    actions.push({ key: 'init', label: '✚ Set up this repo for Yor', hint: 'yorh init', value: { kind: 'exec', cmd: 'yorh', args: ['init'], label: 'yorh init' } });
    actions.push({ key: 'oc', label: '▶ Start opencode here', hint: 'without a project manual', value: { kind: 'exec', cmd: 'opencode', args: [], label: 'opencode' } });
  } else {
    actions.push({ key: 'oc', label: '▶ Start opencode here', hint: 'not a git repo', value: { kind: 'exec', cmd: 'opencode', args: [], label: 'opencode' } });
  }
  actions.push(
    { key: 'status', label: '♥ Health check', hint: 'doctor', value: { kind: 'tab', tab: 'Status' } },
    { key: 'models', label: '⚙ Switch models', hint: cur.provider, value: { kind: 'tab', tab: 'Models' } },
    { key: 'projects', label: '▤ Projects and reports', hint: `${list.length}`, value: { kind: 'tab', tab: 'Projects' } },
    { key: 'help', label: '? Keys and guide', value: { kind: 'tab', tab: 'Help' } },
  );

  const wide = cols >= 96;
  const health = doctorBusy ? (
    <Spinner label="checking…" />
  ) : doctor ? (
    <Text>
      <Text color={doctor.failed ? theme.bad : theme.ok}>●</Text> {doctor.summary || 'checked'}
    </Text>
  ) : (
    <Text color={theme.dim}>not checked</Text>
  );

  const recent = [...list].sort((a, b) => b.reports.length - a.reports.length).slice(0, Math.max(1, height - 22));

  return (
    <Box flexDirection="column">
      {/* Hero */}
      <Box flexDirection="column" marginBottom={1}>
        <Box>
          {cols >= 64 ? <Logo /> : <SmallLogo />}
          {wide ? (
            <Box marginLeft={4}>
              <Sky />
            </Box>
          ) : null}
        </Box>
        <Text>
          <Text color={theme.dim}>{TAGLINE}</Text>
          <Text color={theme.dim}>  ·  yorh {version}  ·  your AI dev partner on opencode</Text>
        </Text>
      </Box>

      <Box>
        <Panel title="Start" width={wide ? 46 : undefined}>
          <List items={actions} height={actions.length} active={active} onSelect={(it) => onAction(it.value)} />
        </Panel>

        {wide ? (
          <Box flexDirection="column" flexGrow={1} marginLeft={1}>
            <Panel title="At a glance">
              <Text wrap="truncate">Health    {health}</Text>
              <Text wrap="truncate">
                Models    <Text color={theme.accent}>{cur.provider}</Text>
                <Text color={theme.dim}>  plan </Text>{cur.plan.replace(/^[^/]+\//, '')}
                <Text color={theme.dim}>  build </Text>{cur.build.replace(/^[^/]+\//, '')}
              </Text>
              <Text wrap="truncate">
                Here      {tilde(cwd)}
                {branch ? <Text color={theme.dim}>  ⎇ {branch}</Text> : null}
              </Text>
              <Text wrap="truncate">
                {'          '}
                {here ? (
                  <Text color={theme.ok}>✓ Yor project “{here.slug}”</Text>
                ) : isRepo ? (
                  <Text color={theme.warn}>! not set up yet (yorh init)</Text>
                ) : (
                  <Text color={theme.dim}>not a git repo</Text>
                )}
              </Text>
            </Panel>
            <Panel title="Projects">
              {recent.length ? (
                recent.map((p) => (
                  <Text key={p.slug} wrap="truncate">
                    <Text color={p.linked ? theme.ok : theme.dim}>{p.linked ? '●' : '○'}</Text> {p.slug.padEnd(18)}
                    <Text color={theme.dim}>
                      {String(p.reports.length).padStart(3)} reports  {p.repo ? tilde(p.repo) : ''}
                    </Text>
                  </Text>
                ))
              ) : (
                <Text color={theme.dim}>none yet: cd into a repo and run yorh init</Text>
              )}
            </Panel>
          </Box>
        ) : null}
      </Box>

      <Box marginTop={1}>
        <Text wrap="truncate">
          <Text color={theme.accent}>✦ Tip </Text>
          <Text color={theme.dim}>{TIPS[tip]}</Text>
        </Text>
      </Box>
    </Box>
  );
}
