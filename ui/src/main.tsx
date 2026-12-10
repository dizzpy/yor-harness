import React, { useCallback, useEffect, useState } from 'react';
import { Box, Text, render, useApp, useInput } from 'ink';
import { spawnSync } from 'node:child_process';
import { theme } from './components.js';
import { SmallLogo } from './art.js';
import { Home, type HomeAction } from './screens/Home.js';
import { Status } from './screens/Status.js';
import { Models } from './screens/Models.js';
import { Projects } from './screens/Projects.js';
import { Help } from './screens/Help.js';
import { Setup, type SetupState } from './screens/Setup.js';
import { current } from './lib/state.js';
import { readVersions, tilde, YORH_BIN } from './lib/env.js';
import { parseDoctor, type DoctorReport } from './lib/doctor.js';
import { yorh } from './lib/run.js';

const TABS = ['Home', 'Status', 'Models', 'Projects', 'Help'] as const;

// A command to run in the real terminal after the dashboard closes (opencode, yorh init).
// With `resume`, the dashboard opens again afterwards at that setup step.
let after: { cmd: string; args: string[]; resume?: SetupState } | undefined;
const pending = () => after; // set from callbacks while the app runs
// Ctrl+C that cancelled a handed-off command can arrive late: ignore it briefly after coming back.
let resumedAt = 0;

function useSize() {
  const stdout = process.stdout;
  const [size, setSize] = useState({ cols: stdout.columns || 100, rows: stdout.rows || 30 });
  useEffect(() => {
    const on = () => setSize({ cols: stdout.columns || 100, rows: stdout.rows || 30 });
    stdout.on('resize', on);
    return () => {
      stdout.off('resize', on);
    };
  }, [stdout]);
  return size;
}

function App({ setup }: { setup?: SetupState }) {
  const { exit } = useApp();
  const { cols, rows } = useSize();
  const [tab, setTab] = useState(0);
  const [wizard, setWizard] = useState<SetupState | undefined>(setup);
  // A screen that needs every key (typing a filter, reading a file) sets capture.
  const [capture, setCapture] = useState(false);

  // One doctor run, shared by Home (summary) and Status (full list).
  const [report, setReport] = useState<DoctorReport>();
  const [busy, setBusy] = useState<string>();
  const check = useCallback(async (online: boolean) => {
    setBusy(online ? 'Running doctor with test calls (can take ~30s)…' : 'Running doctor…');
    const r = await yorh(online ? ['doctor'] : ['doctor', '--offline'], process.cwd());
    setReport(parseDoctor(r.output, r.code));
    setBusy(undefined);
  }, []);
  useEffect(() => {
    if (!wizard) void check(false);
  }, [check, wizard]);

  const onAction = (a: HomeAction) => {
    if (a.kind === 'tab') setTab(TABS.indexOf(a.tab as (typeof TABS)[number]));
    else {
      after = { cmd: a.cmd === 'yorh' ? YORH_BIN : a.cmd, args: a.args };
      exit();
    }
  };

  useInput((input, key) => {
    if (key.ctrl && input === 'c') {
      if (Date.now() - resumedAt > 1500) exit();
      return;
    }
    if (capture) return;
    if (input === 'q') exit();
    if (wizard) return;
    else if (key.tab || key.rightArrow) setTab((t) => (t + (key.shift ? TABS.length - 1 : 1)) % TABS.length);
    else if (key.leftArrow) setTab((t) => (t + TABS.length - 1) % TABS.length);
    else if (input >= '1' && input <= String(TABS.length) && input.length === 1) setTab(Number(input) - 1);
    else if (input === 'h' || key.escape) setTab(0);
  });

  const body = Math.max(5, rows - 5);
  const screen = TABS[tab];

  if (wizard)
    return (
      <Box flexDirection="column" width={cols} height={rows - 1}>
        <Box borderStyle="round" borderColor={theme.accent} paddingX={1} justifyContent="space-between">
          <Text>
            <SmallLogo /> <Text color={theme.dim}> setup</Text>
          </Text>
          <Text color={theme.dim}>q quit</Text>
        </Box>
        <Box flexDirection="column" paddingX={1} flexGrow={1}>
          <Setup
            initial={wizard}
            cols={cols - 2}
            active
            onHandoff={(cmd, args, resume) => {
              after = { cmd, args, resume };
              exit();
            }}
            onFinish={() => setWizard(undefined)}
          />
        </Box>
      </Box>
    );
  return (
    <Box flexDirection="column" width={cols} height={rows - 1}>
      <Box borderStyle="round" borderColor={theme.accent} paddingX={1} justifyContent="space-between">
        <Text>
          <SmallLogo />
          {TABS.map((t, i) => (
            <Text key={t}>
              {'   '}
              <Text color={i === tab ? theme.accent : theme.dim} bold={i === tab} underline={i === tab}>
                {i + 1} {t}
              </Text>
            </Text>
          ))}
        </Text>
        <Text color={theme.dim}>{tilde(process.cwd())}</Text>
      </Box>
      <Box flexDirection="column" paddingX={1} flexGrow={1}>
        {screen === 'Home' ? (
          <Home active={!capture} cols={cols - 2} height={body} doctor={report} doctorBusy={Boolean(busy)} onAction={onAction} />
        ) : null}
        {screen === 'Status' ? <Status active={!capture} height={body} report={report} busy={busy} check={(o) => void check(o)} /> : null}
        {screen === 'Models' ? <Models active height={body} setCapture={setCapture} /> : null}
        {screen === 'Projects' ? <Projects active height={body} setCapture={setCapture} /> : null}
        {screen === 'Help' ? <Help /> : null}
      </Box>
      <Text color={theme.dim}> 1-5 / tab switch · ↑↓ move · enter open · esc back · h home · q quit</Text>
    </Box>
  );
}

if (!process.stdin.isTTY) {
  console.error('yorh ui needs an interactive terminal.');
  process.exit(1);
}

// Full-screen: use the terminal's alternate screen and restore it on exit.
let inAlt = false;
const enterAlt = () => {
  process.stdout.write('\x1b[?1049h\x1b[2J\x1b[H'); // alternate screen, cleared
  inAlt = true;
};
const leaveAlt = () => {
  if (inAlt) process.stdout.write('\x1b[?1049l');
  inAlt = false;
};
process.on('exit', leaveAlt);
// In raw mode Ctrl+C arrives as a key (handled in App). A real SIGINT only comes while a handed-off
// command (e.g. opencode auth login) has the terminal; that one is for the command, not for us.
process.on('SIGINT', () => {});

// `yor setup`, or the first run on this Mac, opens the setup wizard.
// After an upgrade (new version, files moved), reapply the settings with the saved provider.
const now = current();
const version = readVersions().YORH_VERSION ?? '';
let setup: SetupState | undefined =
  process.argv[2] === 'setup' || !now.installed
    ? { step: 'welcome' }
    : now.configVersion && version && now.configVersion !== version
      ? { step: 'install', provider: now.provider as SetupState['provider'] }
      : undefined;

for (;;) {
  after = undefined;
  enterAlt();
  const app = render(<App setup={setup} />, { exitOnCtrlC: false });
  await app.waitUntilExit();
  leaveAlt();
  const job = pending();
  if (!job) break;
  // Hand the terminal to the chosen command.
  const r = spawnSync(job.cmd, job.args, { stdio: 'inherit', cwd: process.cwd() });
  if (!job.resume) process.exit(r.status ?? 0);
  setup = job.resume; // back into the wizard where we left off
  resumedAt = Date.now();
}
