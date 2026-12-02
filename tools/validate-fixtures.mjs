// Windows fixture audit entry point; no credentials or network calls.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { validateLibrary } from '../service/worker/contract.js';
export { validateLibrary, selection } from '../service/worker/contract.js';
export const fixtureURL = new URL('../ios/Core/Resources/lessons.json', import.meta.url);
export const loadFixtures = () => JSON.parse(readFileSync(fixtureURL, 'utf8'));
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  console.log('Fixture validation passed:', validateLibrary(loadFixtures()));
}
