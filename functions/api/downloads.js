// Cloudflare Pages Function: GET /api/downloads
// Reads the live download counters straight from GitHub when the dashboard
// loads, so the number is never a day old. The repo is public, so no token is
// required; the answer is cached at the edge for a minute to stay well inside
// GitHub's unauthenticated rate limit. If GitHub refuses or is unreachable the
// caller falls back to the snapshot files, and says so.

const REPO = 'hemaqq126-cmd/sakina-v13';
const TTL = 60;

function json(body, status, cacheSeconds) {
  return new Response(JSON.stringify(body), {
    status: status || 200,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'public, max-age=' + (cacheSeconds || 0),
      'access-control-allow-origin': '*'
    }
  });
}

export async function onRequestGet({ request, env }) {
  const cache = caches.default;
  const key = new Request(new URL('/api/downloads', request.url).toString(), { method: 'GET' });

  const cached = await cache.match(key);
  if (cached) return cached;

  const headers = {
    accept: 'application/vnd.github+json',
    'user-agent': 'tazkeer-dashboard'
  };
  if (env && env.CF_GITHUB_TOKEN) headers.authorization = 'Bearer ' + env.CF_GITHUB_TOKEN;

  let res;
  try {
    res = await fetch('https://api.github.com/repos/' + REPO + '/releases?per_page=100', { headers });
  } catch (e) {
    return json({ ok: false, error: 'could not reach github' }, 200, 0);
  }

  if (!res.ok) {
    return json({ ok: false, error: 'github answered ' + res.status }, 200, 0);
  }

  let releases;
  try {
    releases = await res.json();
  } catch (e) {
    return json({ ok: false, error: 'github sent something unreadable' }, 200, 0);
  }

  let total = 0;
  const out = releases.map(function (r) {
    const assets = (r.assets || []).map(function (a) {
      return { name: a.name, downloads: a.download_count, size: a.size };
    });
    const sum = assets.reduce(function (n, a) { return n + (a.downloads || 0); }, 0);
    total += sum;
    return {
      tag: r.tag_name,
      name: r.name || r.tag_name,
      published_at: r.published_at,
      url: r.html_url,
      downloads: sum,
      assets: assets
    };
  });
  out.sort(function (a, b) { return String(b.published_at || '').localeCompare(String(a.published_at || '')); });

  const body = {
    ok: true,
    live: true,
    read_at: new Date().toISOString(),
    generated_at: new Date().toISOString(),
    total: total,
    releases: out
  };

  const response = json(body, 200, TTL);
  try {
    await cache.put(key, response.clone());
  } catch (e) {
    // a cache miss on the next load is fine
  }
  return response;
}
