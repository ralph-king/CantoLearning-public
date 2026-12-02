import test from 'node:test';
import assert from 'node:assert/strict';
import { selectSimulator } from '../tools/select-simulator.mjs';
const udid = '11111111-2222-3333-4444-555555555555';
const device = (name, isAvailable = true) => ({ name, isAvailable, udid });
test('selects an available iPad matching the selected SDK', () => {
  assert.equal(selectSimulator({ devices: { 'com.apple.CoreSimulator.SimRuntime.iOS-18-5': [device('iPhone 16'), device('iPad Pro', false), device('iPad Air')] } }, '18.5'), udid);
});
test('matches the approved iPadOS 27.2 family and tolerates an SDK patch version', () => {
  assert.equal(selectSimulator({ devices: { 'com.apple.CoreSimulator.SimRuntime.iOS-27-2': [device('iPad (A16)')] } }, '27.2.1'), udid);
});
test('fails clearly instead of silently choosing iPhone or incompatible runtime', () => {
  for (const data of [{}, { devices: {} }, { devices: { 'com.apple.CoreSimulator.SimRuntime.iOS-18-5': [device('iPhone')] } }, { devices: { 'com.apple.CoreSimulator.SimRuntime.iOS-26-2': [device('iPad')] } }]) {
    assert.throws(() => selectSimulator(data, '18.5'), /No available iPad/);
  }
});
