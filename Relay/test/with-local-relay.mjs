// Run from the repository root after npm ci in Relay. Keep the test relay
// on loopback and use an ephemeral port so a developer's relay can stay up.
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { createRelay } from '../src/relay.ts';

const token = randomBytes(24).toString('hex');
const relay = createRelay({ token });
relay.server.listen(0, '127.0.0.1');
await once(relay.server, 'listening');
try {
  const tests = spawn('make', ['test'], {
    stdio: 'inherit',
    env: {
      ...process.env,
      RELAY_TEST_URL: `ws://127.0.0.1:${relay.server.address().port}`,
      RELAY_TEST_TOKEN: token,
    },
  });
  const [code] = await once(tests, 'exit');
  process.exitCode = code ?? 1;
} finally {
  await relay.close();
}
