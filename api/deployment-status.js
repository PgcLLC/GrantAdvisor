// Hosted deploys intentionally fail closed until a real authenticated API and
// database adapter are available. Never start the local SQLite demo here.
export default function handler(req, res) {
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.statusCode = 503;
  res.end(JSON.stringify({
    status: 'unavailable',
    environment: 'hosted-preview',
    database: 'not-connected',
    code: 'BACKEND_NOT_CONFIGURED',
    message: 'The hosted frontend is available. Secure authentication and the staging database integration are not yet configured.'
  }));
}
