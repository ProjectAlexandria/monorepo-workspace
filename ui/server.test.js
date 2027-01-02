import { test } from 'node:test';
import assert from 'node:assert';
import { server } from './server.js';
test('unknown route is 404', async () => {
  await new Promise(r => server.listen(0, r));
  const res = await fetch(`http://127.0.0.1:${server.address().port}/nope`);
  assert.equal(res.status, 404);
  server.close();
});
test('serves the UI', async () => {
  await new Promise(r => server.listen(0, r));
  const res = await fetch(`http://127.0.0.1:${server.address().port}/`);
  assert.match(await res.text(), /Alexandria data browser/);
  server.close();
});
