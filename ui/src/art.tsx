import React, { useEffect, useState } from 'react';
import { Box, Text } from 'ink';

// Block-letter logo. Colours run violet → pink across the letters.
const LOGO = [
  '██╗   ██╗ ██████╗ ██████╗ ',
  '╚██╗ ██╔╝██╔═══██╗██╔══██╗',
  ' ╚████╔╝ ██║   ██║██████╔╝',
  '  ╚██╔╝  ██║   ██║██╔══██╗',
  '   ██║   ╚██████╔╝██║  ██║',
  '   ╚═╝    ╚═════╝ ╚═╝  ╚═╝',
];

const FROM = [0x7c, 0x3a, 0xed]; // violet
const TO = [0xf4, 0x72, 0xb6]; // pink

function mix(t: number): string {
  const c = FROM.map((f, i) => Math.round(f + (TO[i]! - f) * t));
  return '#' + c.map((n) => n.toString(16).padStart(2, '0')).join('');
}

export function Logo() {
  const width = LOGO[0]!.length;
  return (
    <Box flexDirection="column">
      {LOGO.map((line, y) => (
        <Text key={y}>
          {/* Group runs of 2 chars per colour step to keep the node count small. */}
          {Array.from({ length: Math.ceil(line.length / 2) }, (_, i) => {
            const chunk = line.slice(i * 2, i * 2 + 2);
            return (
              <Text key={i} color={mix((i * 2 + y) / (width + LOGO.length))}>
                {chunk}
              </Text>
            );
          })}
        </Text>
      ))}
    </Box>
  );
}

export function SmallLogo() {
  return (
    <Text bold>
      <Text color={mix(0)}>Y</Text>
      <Text color={mix(0.5)}>O</Text>
      <Text color={mix(1)}>R</Text>
    </Text>
  );
}

// A small night sky that twinkles: original abstract artwork next to the logo.
const SKY = [
  '   ·    ✦        ·   ⋆   ',
  ' ⋆    ·    ·  ✧        · ',
  '     ✧   ╲   ·    ·  ✦   ',
  ' ·        ╲ ⋆   ·        ',
  '    ⋆   ·  ✦━━━━   ·  ⋆   ',
  '  ·   ✧    ╱   ·      ·  ',
];
const STARS = new Set(['·', '⋆', '✦', '✧']);

export function Sky() {
  const [tick, setTick] = useState(0);
  useEffect(() => {
    const t = setInterval(() => setTick((n) => n + 1), 700);
    return () => clearInterval(t);
  }, []);
  return (
    <Box flexDirection="column">
      {SKY.map((line, y) => (
        <Text key={y}>
          {[...line].map((ch, x) => {
            if (!STARS.has(ch)) return <Text key={x} color="#C4B5FD">{ch}</Text>;
            // Each star brightens on its own rhythm.
            const on = (x * 7 + y * 13 + tick) % 5 === 0;
            return (
              <Text key={x} color={on ? '#FDF4FF' : ch === '·' ? '#6B5B95' : '#A78BFA'} bold={on}>
                {on && ch === '·' ? '✦' : ch}
              </Text>
            );
          })}
        </Text>
      ))}
    </Box>
  );
}

export const TAGLINE = 'plan · build · prove';
