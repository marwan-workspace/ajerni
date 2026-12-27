import assert from 'node:assert/strict';

// Use the same privateRead checks (HTTP 200 and no-store) on every page.
// A broken cursor must fail verification, never count as proof of privacy.
export async function containsPrivateItem(read, path, token, id) {
  const seen = new Set();
  let page = path;
  for (;;) {
    const { items, nextCursor } = await read(page, token);
    assert.ok(Array.isArray(items), path);
    if (items.some((item) => item.id === id)) return true;
    if (nextCursor == null) return false;
    assert.ok(
      typeof nextCursor === 'string' && nextCursor.trim() && !seen.has(nextCursor) && seen.size < 1000,
      'Invalid or repeated cursor for ' + path,
    );
    seen.add(nextCursor);
    page = path + '?cursor=' + encodeURIComponent(nextCursor);
  }
}
