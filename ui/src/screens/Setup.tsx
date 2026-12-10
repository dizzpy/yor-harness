// First-run wizard: pick models → install (live) → sign in → check → done.
import React, { useEffect, useState } from 'react';
import { Box, Text, useInput } from 'ink';
import { List, Spinner, theme, type ListItem } from '../components.js';
import { Logo, SmallLogo } from '../art.js';
import { providers, type ProviderId } from '../lib/state.js';
import { run, yorh } from '../lib/run.js';
import { parseDoctor, type DoctorReport } from '../lib/doctor.js';

export type SetupStep = 'welcome' | 'provider' | 'install' | 'login' | 'check' | 'done';
export interface SetupState {
  step: SetupStep;
  provider?: ProviderId;
}

const AUTH: Record<ProviderId, { id: string; label: string; optional: boolean; key?: string }> = {
  free: { id: 'opencode', label: 'OpenCode', optional: true },
  openrouter: { id: 'openrouter', label: 'OpenRouter', optional: false, key: 'OPENROUTER_API_KEY' },
  deepseek: { id: 'deepseek', label: 'DeepSeek', optional: false, key: 'DEEPSEEK_API_KEY' },
};

const STEPS: { id: SetupStep; label: string }[] = [
  { id: 'provider', label: 'Models' },
  { id: 'install', label: 'Install' },
  { id: 'login', label: 'Sign in' },
  { id: 'check', label: 'Check' },
  { id: 'done', label: 'Ready' },
];

function Progress({ step }: { step: SetupStep }) {
  const at = STEPS.findIndex((s) => s.id === step);
  return (
    <Text>
      {STEPS.map((s, i) => (
        <Text key={s.id}>
          <Text color={i < at ? theme.ok : i === at ? theme.accent : theme.dim} bold={i === at}>
            {i < at ? '✓' : i === at ? '●' : '○'} {s.label}
          </Text>
          {i < STEPS.length - 1 ? <Text color={theme.dim}>  ──  </Text> : null}
        </Text>
      ))}
    </Text>
  );
}

async function signedIn(provider: ProviderId): Promise<boolean> {
  const a = AUTH[provider];
  if (a.key && process.env[a.key]) return true;
  const r = await run('opencode', ['auth', 'list']);
  return new RegExp(`^${a.id}\\b`, 'im').test(r.output);
}

export function Setup({
  initial,
  cols,
  active,
  onHandoff,
  onFinish,
}: {
  initial: SetupState;
  cols: number;
  active: boolean;
  // Leave the UI, run a command in the real terminal, then come back at `resume`.
  onHandoff: (cmd: string, args: string[], resume: SetupState) => void;
  onFinish: () => void;
}) {
  const [st, setSt] = useState<SetupState>(initial);
  const [lines, setLines] = useState<string[]>([]);
  const [failed, setFailed] = useState<string>();
  const [auth, setAuth] = useState<boolean>();
  const [report, setReport] = useState<DoctorReport>();
  const [attempt, setAttempt] = useState(0); // bump to rerun the current step
  const [noOpencode, setNoOpencode] = useState(false);
  const provs = providers();
  const prov = provs.find((p) => p.id === st.provider);

  // Install: stream yorh install and keep the meaningful lines.
  useEffect(() => {
    if (st.step !== 'install' || !st.provider) return;
    setLines([]);
    setFailed(undefined);
    setNoOpencode(false);
    let cancelled = false;
    void (async () => {
    // opencode first: Yor is config on top of it.
    const oc = await run('opencode', ['--version']);
    if (cancelled) return;
    if (oc.code !== 0) {
      setNoOpencode(true);
      return;
    }
    await yorh(['install', '--yes', '--provider', st.provider!], undefined, (l) => {
      if (/^==> |^\s+[✓✗!] |^yorh:/.test(l)) setLines((ls) => [...ls, l]);
    }).then((r) => {
      if (cancelled) return;
      if (r.code === 0) setSt((s) => ({ ...s, step: 'login' }));
      else setFailed(r.output.split('\n').filter((l) => /✗|yorh:/.test(l)).slice(-4).join('\n') || 'install failed');
    });
    })();
    return () => {
      cancelled = true;
    };
  }, [st.step, st.provider, attempt]);

  // Sign in: skip ahead if already signed in.
  useEffect(() => {
    if (st.step !== 'login' || !st.provider) return;
    setAuth(undefined);
    void signedIn(st.provider).then((ok) => {
      setAuth(ok);
      if (ok) setTimeout(() => setSt((s) => ({ ...s, step: 'check' })), 900);
    });
  }, [st.step, st.provider]);

  // Check: doctor with real test calls.
  useEffect(() => {
    if (st.step !== 'check') return;
    setReport(undefined);
    void yorh(['doctor']).then((r) => {
      setReport(parseDoctor(r.output, r.code));
    });
  }, [st.step, attempt]);

  useInput(
    (input, key) => {
      if (st.step === 'welcome' && key.return) setSt({ step: 'provider' });
      else if (st.step === 'install' && noOpencode && key.return)
        onHandoff('brew', ['install', 'opencode'], { step: 'install', provider: st.provider });
      else if (st.step === 'install' && failed && input === 'r') setAttempt((n) => n + 1);
      else if (st.step === 'install' && failed && key.escape) setSt({ step: 'provider' });
      else if (st.step === 'login' && auth === false) {
        const a = AUTH[st.provider!];
        if (key.return) onHandoff('opencode', ['auth', 'login', a.id], { step: 'login', provider: st.provider });
        else if (input === 's') setSt((s) => ({ ...s, step: 'check' }));
      } else if (st.step === 'check' && report) {
        if (key.return) setSt((s) => ({ ...s, step: 'done' }));
        else if (input === 'r') setAttempt((n) => n + 1);
      } else if (st.step === 'done' && key.return) onFinish();
    },
    { isActive: active },
  );

  const providerItems: ListItem<ProviderId>[] = provs.map((p) => ({
    key: p.id,
    label: p.id === 'free' ? `${p.name}  (start here)` : p.name,
    hint: p.note,
    value: p.id,
  }));

  return (
    <Box flexDirection="column">
      {st.step === 'welcome' ? (
        <Box flexDirection="column">
          {cols >= 64 ? <Logo /> : <SmallLogo />}
          <Text> </Text>
          <Text bold>Welcome. Let's set up Yor on this Mac.</Text>
          <Text color={theme.dim}>Yor turns opencode into a careful developer: plan → approve → build → test, and it never commits for you.</Text>
          <Text color={theme.dim}>This takes about a minute: pick models, install, sign in, check.</Text>
          <Text> </Text>
          <Text>
            Press <Text color={theme.accent} bold>enter</Text> to start · <Text color={theme.accent}>q</Text> to quit
          </Text>
        </Box>
      ) : (
        <Box flexDirection="column">
          <Box marginBottom={1}>
            <Progress step={st.step} />
          </Box>

          {st.step === 'provider' ? (
            <Box flexDirection="column">
              <Text bold>Which models should Yor use?</Text>
              <Text color={theme.dim}>You can change this any time on the Models screen.</Text>
              <Text> </Text>
              <List items={providerItems} height={3} active={active} onSelect={(it) => setSt({ step: 'install', provider: it.value })} />
              {(() => {
                const p = provs[0]!;
                return <Text color={theme.dim}>{'\n'}Free: plan {p.plan.replace(/^[^/]+\//, '')}, build {p.build.replace(/^[^/]+\//, '')}. Switch to DeepSeek for real work.</Text>;
              })()}
            </Box>
          ) : null}

          {st.step === 'install' && noOpencode ? (
            <Box flexDirection="column">
              <Text bold>opencode is not installed yet</Text>
              <Text color={theme.dim}>Yor runs on opencode, the open-source coding agent. It installs with Homebrew in a minute.</Text>
              <Text> </Text>
              <Text>
                <Text color={theme.accent} bold>enter</Text> install it now (brew install opencode) · <Text color={theme.accent}>q</Text> quit
              </Text>
            </Box>
          ) : null}

          {st.step === 'install' && !noOpencode ? (
            <Box flexDirection="column">
              {failed ? (
                <Text bold color={theme.bad}>Install failed</Text>
              ) : (
                <Spinner label={`Installing Yor with ${prov?.name ?? st.provider}…`} />
              )}
              {lines.slice(-12).map((l, i) => (
                <Text key={i} wrap="truncate" color={l.startsWith('==>') ? theme.accent : /✗|yorh:/.test(l) ? theme.bad : undefined}>
                  {l.replace(/^==> /, '')}
                </Text>
              ))}
              {failed ? (
                <Text>
                  {'\n'}
                  <Text color={theme.dim}>{failed}</Text>
                  {'\n'}r retry · esc choose again · q quit
                </Text>
              ) : null}
            </Box>
          ) : null}

          {st.step === 'login' && st.provider ? (
            <Box flexDirection="column">
              {auth === undefined ? <Spinner label="Checking sign-in… (the first time opencode can take ~20s to start)" /> : null}
              {auth === true ? <Text color={theme.ok}>✓ Signed in to {AUTH[st.provider].label}</Text> : null}
              {auth === false ? (
                <Box flexDirection="column">
                  <Text bold>Sign in to {AUTH[st.provider].label}</Text>
                  <Text color={theme.dim}>
                    {st.provider === 'free'
                      ? 'Free models work through your OpenCode account.'
                      : `Paste your ${AUTH[st.provider].label} API key when asked. It is stored by opencode, not by Yor.`}
                  </Text>
                  <Text> </Text>
                  <Text>
                    <Text color={theme.accent} bold>enter</Text> sign in now · <Text color={theme.accent}>s</Text>{' '}
                    {AUTH[st.provider].optional ? 'skip' : 'skip for now (Yor will not work until you sign in)'}
                  </Text>
                </Box>
              ) : null}
            </Box>
          ) : null}

          {st.step === 'check' ? (
            report ? (
              <Box flexDirection="column">
                <Text bold>
                  <Text color={report.failed ? theme.bad : theme.ok}>●</Text> {report.summary}
                </Text>
                {report.sections
                  .flatMap((s) => s.items.filter((i) => i.kind === 'bad' || i.kind === 'warn').map((i) => ({ ...i, s: s.title })))
                  .slice(0, 6)
                  .map((i, n) => (
                    <Text key={n} wrap="truncate" color={i.kind === 'bad' ? theme.bad : theme.warn}>
                      {i.kind === 'bad' ? '✗' : '!'} {i.text}
                      {i.detail[0] ? <Text color={theme.dim}>  → {i.detail[0]}</Text> : null}
                    </Text>
                  ))}
                <Text>
                  {'\n'}
                  <Text color={theme.accent} bold>enter</Text> continue · <Text color={theme.accent}>r</Text> check again
                </Text>
              </Box>
            ) : (
              <Spinner label="Checking everything, including a tiny test call to each model…" />
            )
          ) : null}

          {st.step === 'done' ? (
            <Box flexDirection="column">
              <Text bold color={theme.ok}>✓ Yor is ready.</Text>
              <Text> </Text>
              <Text>
                From now on, type <Text bold color={theme.accent}>yor</Text> in any terminal to open this dashboard.
              </Text>
              <Text>
                In a project: <Text color={theme.accent}>cd ~/your-project</Text> → <Text color={theme.accent}>yor</Text> → “Set up this repo” → “Start opencode here”.
              </Text>
              <Text> </Text>
              <Text>
                Press <Text color={theme.accent} bold>enter</Text> to open the dashboard.
              </Text>
            </Box>
          ) : null}
        </Box>
      )}
    </Box>
  );
}
