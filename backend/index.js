export default {
  async fetch(request) {
    const url = new URL(request.url);

    if (url.pathname !== '/api/hash') {
      return Response.json({ error: 'Not found' }, { status: 404 });
    }
    if (request.method !== 'GET') {
      return Response.json({ error: 'Method not allowed' }, {
        status: 405,
        headers: { Allow: 'GET' },
      });
    }

    const input = crypto.getRandomValues(new Uint8Array(32));
    const digest = await crypto.subtle.digest('SHA-256', input);
    const hash = Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, '0')).join('');
    return Response.json({ hash }, { headers: { 'Cache-Control': 'no-store' } });
  },
};
