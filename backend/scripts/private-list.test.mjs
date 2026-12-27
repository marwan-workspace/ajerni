import assert from 'node:assert/strict';
import test from 'node:test';
import { containsPrivateItem } from './private-list.mjs';

test('a report on page two is visible only to its reporter', async () => {
  const path = '/conversation-reports';
  const pages = [];
  const read = async (url, token) => {
    pages.push([url, token]);
    if (url === path) return { items: [{ id: 'other' }], nextCursor: 'a+b/=' };
    assert.equal(url, path + '?cursor=a%2Bb%2F%3D');
    return { items: [{ id: token === 'owner' ? 'wanted' : 'separate' }], nextCursor: null };
  };
  assert.equal(await containsPrivateItem(read, path, 'owner', 'wanted'), true);
  assert.equal(await containsPrivateItem(read, path, 'outsider', 'wanted'), false);
  assert.deepEqual(pages.map(([, token]) => token), ['owner', 'owner', 'outsider', 'outsider']);
});

test('a later-page leak is detected and broken cursor chains fail closed', async () => {
  const leak = async url => url.includes('?')
    ? { items: [{ id: 'private' }] } : { items: [], nextCursor: 'next' };
  assert.equal(await containsPrivateItem(leak, '/reports', 'other', 'private'), true);
  for (const nextCursor of ['repeated', '', 42]) {
    const broken = async () => ({ items: [], nextCursor });
    await assert.rejects(containsPrivateItem(broken, '/reports', 'other', 'private'), /cursor/);
  }
});
