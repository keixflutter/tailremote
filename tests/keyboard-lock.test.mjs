import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// Fullscreen must lock ALL keys so OS shortcuts (Cmd+Tab, Cmd+Space, Alt+Tab, Win)
// reach the remote host instead of the client OS. Locking only ['Escape'] lets them escape.
test('fullscreen keyboard lock captures all keys, not just Escape', () => {
  const src = readFileSync(new URL('../web/app.js', import.meta.url), 'utf8');
  assert.match(src, /navigator\.keyboard\?\.lock\?\.\(\)/);
  assert.doesNotMatch(src, /navigator\.keyboard\?\.lock\?\.\(\[/);
});
