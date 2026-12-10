import React, { useMemo, useState } from 'react';
import { Box, Text, useInput } from 'ink';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { List, Viewer, theme, type ListItem } from '../components.js';
import { projects, readText, type Project } from '../lib/state.js';
import { tilde } from '../lib/env.js';

type Mode = { m: 'list' } | { m: 'files'; p: Project } | { m: 'view'; p: Project; title: string; path: string };

export function Projects({ active, height, setCapture }: { active: boolean; height: number; setCapture: (on: boolean) => void }) {
  const [mode, setModeRaw] = useState<Mode>({ m: 'list' });
  const [hl, setHl] = useState<Project>();
  const list = useMemo(() => projects(), [mode.m]);
  const setMode = (next: Mode) => {
    setCapture(next.m !== 'list');
    setModeRaw(next);
  };

  useInput(
    (_input, key) => {
      if (mode.m === 'files' && key.escape) setMode({ m: 'list' });
    },
    { isActive: active && mode.m === 'files' },
  );

  if (mode.m === 'view')
    return <Viewer title={mode.title} text={readText(mode.path) || '(empty)'} height={Math.max(3, height - 1)} onClose={() => setMode({ m: 'files', p: mode.p })} />;

  if (mode.m === 'files') {
    const p = mode.p;
    const files: ListItem<{ title: string; path: string }>[] = [
      { key: 'manual', label: 'Project manual', hint: tilde(p.manual), value: { title: `${p.slug}: manual`, path: p.manual } },
      ...(p.hasProfile
        ? [{ key: 'profile', label: 'project.yaml', hint: 'yor-skill profile', value: { title: `${p.slug}: project.yaml`, path: join(p.dir, 'project.yaml') } }]
        : []),
      ...p.reports.map((r) => ({ key: r, label: r, value: { title: `${p.slug}: ${r}`, path: join(p.dir, 'reports', r) } })),
    ];
    return (
      <Box flexDirection="column">
        <Text bold color={theme.accent}>
          {p.slug} <Text color={theme.dim}>· enter to read · esc back</Text>
        </Text>
        <List
          items={files}
          height={Math.max(3, height - 2)}
          active={active}
          onSelect={(it) => setMode({ m: 'view', p, title: it.value.title, path: it.value.path })}
        />
        {!p.reports.length ? <Text color={theme.dim}>No reports yet: they appear after /yor-dev, /yor-qa or /yor-fix runs.</Text> : null}
      </Box>
    );
  }

  const cwd = process.cwd();
  const here = list.find((p) => p.repo === cwd);
  const isRepo = existsSync(join(cwd, '.git'));
  const items = list.map((p) => ({
    key: p.slug,
    label: `${p.linked ? '●' : '○'} ${p.slug}`,
    hint: p.repoExists ? tilde(p.repo) : 'repo missing',
    value: p,
  }));

  return (
    <Box flexDirection="column">
      {isRepo && !here ? (
        <Text color={theme.warn}>This folder ({tilde(cwd)}) is not set up for Yor yet: quit and run yorh init.</Text>
      ) : null}
      <Box>
        <Box flexDirection="column" width="45%">
          <Text color={theme.dim}>Projects in ~/.yor/projects · enter for files</Text>
          <List
            items={items}
            height={Math.max(3, height - 3)}
            active={active}
            empty="No projects yet. cd into a repo and run yorh init."
            onHighlight={(it) => setHl(it.value)}
            onSelect={(it) => setMode({ m: 'files', p: it.value })}
          />
        </Box>
        {hl ? (
          <Box flexDirection="column" marginLeft={2} flexGrow={1}>
            <Text bold color={theme.accent}>{hl.slug}</Text>
            <Text wrap="truncate">Repo      {hl.repo ? tilde(hl.repo) : '—'}{hl.repo && !hl.repoExists ? <Text color={theme.bad}> (missing)</Text> : null}</Text>
            <Text wrap="truncate">
              Link      {hl.linked ? <Text color={theme.ok}>.yor-agents.md ✓</Text> : <Text color={theme.warn}>not linked (run yorh init there)</Text>}
            </Text>
            <Text wrap="truncate">Profile   {hl.hasProfile ? <Text color={theme.ok}>project.yaml ✓</Text> : <Text color={theme.dim}>made on the first /yor-dev run</Text>}</Text>
            <Text wrap="truncate">Manual    {tilde(hl.manual)}</Text>
            <Text wrap="truncate">Reports   {hl.reports.length}</Text>
            <Text wrap="truncate" color={theme.dim}>Memory    ~/.yor/vault/projects/{hl.slug} (phase 2)</Text>
          </Box>
        ) : null}
      </Box>
    </Box>
  );
}
