import React, { useState } from 'react';
import { Box, Text, useInput } from 'ink';
import { Icon, Spinner, theme } from '../components.js';
import type { DoctorReport } from '../lib/doctor.js';

type Row = { key: string; node: React.ReactNode };

// The doctor run lives in App, so Home and Status share one result.
export function Status({
  active,
  height,
  report,
  busy,
  check,
}: {
  active: boolean;
  height: number;
  report?: DoctorReport;
  busy?: string;
  check: (online: boolean) => void;
}) {
  const [top, setTop] = useState(0);

  const rows: Row[] = [];
  report?.sections.forEach((s, si) => {
    rows.push({ key: `s${si}`, node: <Text bold color={theme.accent}>{s.title}</Text> });
    s.items.forEach((it, ii) => {
      rows.push({
        key: `s${si}i${ii}`,
        node: (
          <Text wrap="truncate">
            {'  '}
            <Icon kind={it.kind} /> <Text color={it.kind === 'info' ? theme.dim : undefined}>{it.text}</Text>
          </Text>
        ),
      });
      it.detail.forEach((d, di) =>
        rows.push({ key: `s${si}i${ii}d${di}`, node: <Text color={theme.dim} wrap="truncate">{'      ' + d}</Text> }),
      );
    });
  });

  const view = Math.max(3, height - 2);
  const max = Math.max(0, rows.length - view);

  useInput(
    (input, key) => {
      if (busy) return;
      if (input === 'r') {
        setTop(0);
        check(false);
      } else if (input === 't') {
        setTop(0);
        check(true);
      } else if (key.upArrow || input === 'k') setTop((t) => Math.max(0, t - 1));
      else if (key.downArrow || input === 'j') setTop((t) => Math.min(max, t + 1));
      else if (key.pageUp) setTop((t) => Math.max(0, t - view));
      else if (key.pageDown) setTop((t) => Math.min(max, t + view));
    },
    { isActive: active },
  );

  if (busy) return <Spinner label={busy} />;
  if (!report) return null;
  return (
    <Box flexDirection="column">
      <Text>
        {report.failed ? <Text color={theme.bad}>●</Text> : <Text color={theme.ok}>●</Text>}{' '}
        <Text bold>{report.summary || 'Done'}</Text>
        <Text color={theme.dim}>   r recheck · t recheck with test calls · ↑↓ scroll</Text>
      </Text>
      {rows.slice(top, top + view).map((r) => (
        <Box key={r.key}>{r.node}</Box>
      ))}
    </Box>
  );
}
