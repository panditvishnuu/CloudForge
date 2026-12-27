import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { createApp } from '../src/app.js';

let server;
let baseUrl;

before(async () => {
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve, reject) => {
    server.once('listening', resolve);
    server.once('error', reject);
  });
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  if (server) await new Promise((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
});

test('liveness succeeds without a MongoDB connection', async () => {
  const response = await fetch(`${baseUrl}/api/health/live`);

  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { ok: true });
});

test('readiness fails when MongoDB is disconnected', async () => {
  const response = await fetch(`${baseUrl}/api/health/ready`);

  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), { ok: false });
});
