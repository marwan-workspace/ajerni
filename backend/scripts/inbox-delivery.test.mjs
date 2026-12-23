import test from 'node:test';
import assert from 'node:assert/strict';
import { drain } from './inbox-delivery.mjs';

for (const [status, body, result] of [
  [200, { name: 'sent' }, 'sent'],
  [200, {}, 'retry'],
  [404, { error: { details: [{ '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError', errorCode: 'UNREGISTERED' }] } }, 'expired'],
  [404, {}, 'retry'],
  [429, {}, 'retry'],
  [0, {}, 'retry'],
]) test('provider ' + status + ' yields ' + result, async () => {
  const acks = [];
  const requests = [];
  const client = { async rpc(name, args) {
    if (name === 'claim_inbox_alert') return { data: acks.length ? [] :
      [{ delivery_id: 'lease', device_token: 'target', recipient: 'private' }] };
    assert.equal(name, 'finish_inbox_alert');
    acks.push(args);
    return {};
  } };
  const counts = await drain(client, 'project-id', 'oauth', async (_, options) => {
    requests.push(JSON.parse(options.body).message);
    if (!status) throw new Error('offline');
    return Response.json(body, { status });
  });
  assert.equal(counts[result], 1);
  assert.deepEqual(acks, [{ p_delivery: 'lease', p_result: result }]);
  assert.equal(requests.length, 1);
  assert.equal(requests[0].token, 'target');
  const { notificationId, ...route } = requests[0].data;
  assert.match(notificationId, /^[0-9a-f-]{36}$/);
  assert.deepEqual(route, { kind: 'inbox', resourceId: 'inbox' });
  assert.doesNotMatch(JSON.stringify(requests), /lease|private|oauth/);
});
test('no claim when disabled or missing provider credentials', async () => {
  await assert.rejects(drain(null, 'project-id', ''), /configuration/);
});
