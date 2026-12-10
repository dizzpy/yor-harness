import React, { useEffect, useState } from 'react';
import { Box, Text, useInput } from 'ink';

export const theme = {
  accent: '#A78BFA', // Yor violet, matches the yor-plan agent colour
  ok: 'green',
  bad: 'red',
  warn: 'yellow',
  dim: 'gray',
} as const;

const FRAMES = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'];

export function Spinner({ label }: { label: string }) {
  const [i, setI] = useState(0);
  useEffect(() => {
    const t = setInterval(() => setI((n) => (n + 1) % FRAMES.length), 80);
    return () => clearInterval(t);
  }, []);
  return (
    <Text>
      <Text color={theme.accent}>{FRAMES[i]}</Text> {label}
    </Text>
  );
}

export interface ListItem<T> {
  key: string;
  label: string;
  hint?: string;
  value: T;
}

// Scrolling picker: ↑/↓ (or k/j), PgUp/PgDn, Enter. Only listens while `active`.
export function List<T>({
  items,
  height,
  active = true,
  onSelect,
  onHighlight,
  empty = 'nothing here',
  letterKeys = true,
}: {
  items: ListItem<T>[];
  height: number;
  active?: boolean;
  onSelect?: (item: ListItem<T>) => void;
  onHighlight?: (item: ListItem<T>) => void;
  empty?: string;
  letterKeys?: boolean; // j/k navigation; off while the user types a filter
}) {
  const [sel, setSel] = useState(0);
  const idx = Math.min(sel, Math.max(0, items.length - 1));

  useEffect(() => {
    if (items[idx]) onHighlight?.(items[idx]!);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [idx, items]);

  useInput(
    (input, key) => {
      if (!items.length) return;
      const move = (d: number) => setSel(Math.max(0, Math.min(items.length - 1, idx + d)));
      if (key.upArrow || (letterKeys && input === 'k')) move(-1);
      else if (key.downArrow || (letterKeys && input === 'j')) move(1);
      else if (key.pageUp) move(-height);
      else if (key.pageDown) move(height);
      else if (key.return) onSelect?.(items[idx]!);
    },
    { isActive: active },
  );

  if (!items.length) return <Text color={theme.dim}>{empty}</Text>;
  const top = Math.max(0, Math.min(idx - Math.floor(height / 2), items.length - height));
  const shown = items.slice(top, top + height);
  return (
    <Box flexDirection="column">
      {shown.map((it, i) => {
        const on = top + i === idx;
        return (
          <Text key={it.key} wrap="truncate">
            <Text color={on ? theme.accent : undefined} bold={on}>
              {on ? '› ' : '  '}
              {it.label}
            </Text>
            {it.hint ? <Text color={theme.dim}>  {it.hint}</Text> : null}
          </Text>
        );
      })}
      {items.length > height ? (
        <Text color={theme.dim}>
          {idx + 1}/{items.length}
        </Text>
      ) : null}
    </Box>
  );
}

// Scrollable text: ↑/↓, PgUp/PgDn, g/G. Esc/q calls onClose.
export function Viewer({ title, text, height, onClose }: { title: string; text: string; height: number; onClose: () => void }) {
  const lines = text.split('\n');
  const [top, setTop] = useState(0);
  const max = Math.max(0, lines.length - height);
  useInput((input, key) => {
    if (key.escape || input === 'q') onClose();
    else if (key.upArrow || input === 'k') setTop((t) => Math.max(0, t - 1));
    else if (key.downArrow || input === 'j') setTop((t) => Math.min(max, t + 1));
    else if (key.pageUp) setTop((t) => Math.max(0, t - height));
    else if (key.pageDown || input === ' ') setTop((t) => Math.min(max, t + height));
    else if (input === 'g') setTop(0);
    else if (input === 'G') setTop(max);
  });
  return (
    <Box flexDirection="column">
      <Text bold color={theme.accent} wrap="truncate">
        {title} <Text color={theme.dim}>(esc back · ↑↓ scroll · {Math.min(lines.length, top + height)}/{lines.length})</Text>
      </Text>
      {lines.slice(top, top + height).map((l, i) => (
        <Text key={top + i} wrap="truncate">
          {l || ' '}
        </Text>
      ))}
    </Box>
  );
}

export function Icon({ kind }: { kind: 'ok' | 'bad' | 'warn' | 'info' }) {
  if (kind === 'ok') return <Text color={theme.ok}>✓</Text>;
  if (kind === 'bad') return <Text color={theme.bad}>✗</Text>;
  if (kind === 'warn') return <Text color={theme.warn}>!</Text>;
  return <Text color={theme.dim}>·</Text>;
}
