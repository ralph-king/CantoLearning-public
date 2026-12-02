import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
export function selectSimulator(payload, sdk) {
  const target = sdk.split('.').slice(0, 2).join('-');
  const devices = payload.devices?.[`com.apple.CoreSimulator.SimRuntime.iOS-${target}`] ?? [];
  const selected = devices.filter(d => d.isAvailable && d.name.startsWith('iPad') && /^[A-Fa-f0-9-]{36}$/.test(d.udid))
    .sort((a, b) => a.name.localeCompare(b.name))[0];
  if (!selected) throw Error(`No available iPad simulator for iOS ${sdk}. Inspect artifacts/simulators.json; install a compatible runtime explicitly.`);
  return selected.udid;
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  console.log(selectSimulator(JSON.parse(readFileSync(process.argv[2], 'utf8')), process.argv[3]));
}
