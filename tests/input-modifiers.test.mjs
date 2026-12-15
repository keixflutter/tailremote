import test from 'node:test';
import assert from 'node:assert/strict';
import { keyModifiers } from '../web/input.js';

// The macOS client strips Cmd/Ctrl from shortcut keys it hands to the browser (so the browser
// can't act on Cmd+W, Cmd+`, ...). The viewer must restore them from the modifier keys still held.
test('held modifier keys are added to the event flags', () => {
  assert.equal(keyModifiers(0, new Set(['MetaLeft'])), 8);
  assert.equal(keyModifiers(1, new Set(['MetaRight', 'ControlLeft'])), 1 | 8 | 2);
  assert.equal(keyModifiers(8, new Set()), 8);
});

test('held non-modifier keys add nothing', () => {
  assert.equal(keyModifiers(0, new Set(['KeyW', 'Backquote'])), 0);
});
