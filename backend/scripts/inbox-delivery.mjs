import { randomUUID } from 'node:crypto';
import { createClient } from '@supabase/supabase-js';
import { pathToFileURL } from 'node:url';

// One bounded drain. The scheduler supplies a fresh, short-lived OAuth token.
export async function drain(client, project, bearer, send = fetch) {
  if (!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project ?? '') || !bearer?.trim())
    throw new Error('Missing delivery configuration');
  const counts = { sent: 0, retry: 0, expired: 0 };
  for (let n = 0; n < 25; n++) {
    const { data, error } = await client.rpc('claim_inbox_alert');
    if (error || !Array.isArray(data)) throw new Error('Claim failed');
    if (!data.length) break;
    const [{ delivery_id, device_token }] = data;
    let result = 'retry';
    try {
      const response = await send(
        'https://fcm.googleapis.com/v1/projects/' + project + '/messages:send',
        {
          method: 'POST',
          redirect: 'error',
          headers: { Authorization: 'Bearer ' + bearer, 'Content-Type': 'application/json' },
          signal: AbortSignal.timeout(10000),
          body: JSON.stringify({ message: {
            token: device_token,
            notification: { title: 'Ajerni', body: 'New activity · نشاط جديد' },
            data: { kind: 'inbox', resourceId: 'inbox', notificationId: randomUUID() },
            android: { collapse_key: 'inbox', ttl: '300s', notification: { tag: 'inbox' } },
            apns: { headers: { 'apns-collapse-id': 'inbox' } },
          } }),
        },
      );
      if (response.ok && (await response.json()).name) result = 'sent';
      if (response.status === 404 && (await response.json()).error?.details?.some(
        d => d['@type'] === 'type.googleapis.com/google.firebase.fcm.v1.FcmError'
          && d.errorCode === 'UNREGISTERED',
      )) result = 'expired';
    } catch {
      // Network, timeout or malformed provider response. Never log token-bearing errors.
      result = 'retry';
    }
    const ack = await client.rpc('finish_inbox_alert', { p_delivery: delivery_id, p_result: result });
    if (ack.error) throw new Error('Acknowledgement failed');
    counts[result]++;
    if (result === 'retry') break;
  }
  return counts;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const env = process.env;
  if (env.AJERNI_PUSH_ENABLED !== 'true') console.log('Push disabled');
  else {
    try {
      const url = new URL(env.SUPABASE_URL);
      if (url.protocol !== 'https:' || url.username || url.password) throw new Error();
      const client = createClient(url.origin, env.SUPABASE_SERVICE_ROLE_KEY, {
        auth: { persistSession: false, autoRefreshToken: false },
      });
      const counts = await drain(client, env.FCM_PROJECT_ID, env.FCM_ACCESS_TOKEN);
      console.log(counts);
      if (counts.retry) process.exitCode = 1;
    } catch {
      console.error('Inbox delivery unavailable');
      process.exitCode = 1;
    }
  }
}
