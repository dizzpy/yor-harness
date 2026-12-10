import React from 'react';
import { Box, Text } from 'ink';
import { theme } from '../components.js';

const Row = ({ k, v }: { k: string; v: string }) => (
  <Text wrap="truncate">
    <Text color={theme.accent}>{k.padEnd(34)}</Text>
    {v}
  </Text>
);

export function Help() {
  return (
    <Box flexDirection="column">
      <Text bold>Daily flow</Text>
      <Row k="cd <repo> && yorh init" v="once per project (or after a re-clone)" />
      <Row k="opencode → Tab to yor-plan" v="/yor-dev <id> --plan-only   plan on the stronger model" />
      <Row k="approve → Tab to build" v="/yor-dev <id>   build, test, hand over commit commands" />
      <Row k="/yor-qa <id> · /yor-fix <bug>" v="test the story · fix a bug test-first" />
      <Text> </Text>
      <Text bold>Keys</Text>
      <Row k="1-5 / tab / ← → · h" v="switch screen · home" />
      <Row k="↑ ↓ (j k) · PgUp PgDn" v="move" />
      <Row k="enter · esc" v="open · back" />
      <Row k="q" v="quit" />
      <Text> </Text>
      <Text bold>Where things live</Text>
      <Row k="~/.config/opencode/" v="opencode.json, AGENTS.md, skills (written by yorh install)" />
      <Row k="~/.yor/projects/<slug>/" v="manual, project.yaml, reports, state" />
      <Row k="~/.yor/vault/" v="memory notes, open in Obsidian (phase 2)" />
      <Row k="~/Dev/yor-harness/docs/GUIDE.md" v="the full guide" />
    </Box>
  );
}
