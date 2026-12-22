// Cloudflare Pages Function: GET /api/analytics
// Reads Cloudflare Web Analytics (page views, not cookies, not people) for the
// تذكير landing page and returns the last 30 days as JSON for the dashboard.
//
// Env (set in the Pages project):
//   CF_ANALYTICS_TOKEN  API token with Account Analytics:Read
//   CF_ACCOUNT_ID       account tag
//   CF_SITE_TAG         Web Analytics site tag (the beacon token)

const ENDPOINT = 'https://api.cloudflare.com/client/v4/graphql';
const DAYS = 30;

const QUERY = `query ($account: String!, $site: String!, $from: Date!, $to: Date!) {
  viewer {
    accounts(filter: { accountTag: $account }) {
      totals: rumPageloadEventsAdaptiveGroups(
        limit: 1
        filter: { siteTag: $site, date_geq: $from, date_leq: $to }
      ) {
        count
        sum { visits }
      }
      countries: rumPageloadEventsAdaptiveGroups(
        limit: 20
        filter: { siteTag: $site, date_geq: $from, date_leq: $to }
      ) {
        count
        dimensions { countryName }
      }
    }
  }
}`;

function json(body, status, cacheSeconds) {
  return new Response(JSON.stringify(body), {
    status: status || 200,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'public, max-age=' + (cacheSeconds || 300),
      'access-control-allow-origin': '*'
    }
  });
}

export async function onRequestGet({ env }) {
  const token = env.CF_ANALYTICS_TOKEN;
  const account = env.CF_ACCOUNT_ID;
  const site = env.CF_SITE_TAG;

  if (!token || !account || !site) {
    return json({ ok: false, error: 'analytics is not configured' }, 503, 60);
  }

  const to = new Date();
  const from = new Date(to.getTime() - DAYS * 24 * 60 * 60 * 1000);
  const iso = (d) => d.toISOString().slice(0, 10);

  let res;
  try {
    res = await fetch(ENDPOINT, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        authorization: 'Bearer ' + token
      },
      body: JSON.stringify({
        query: QUERY,
        variables: { account, site, from: iso(from), to: iso(to) }
      })
    });
  } catch (e) {
    return json({ ok: false, error: 'could not reach analytics' }, 502, 30);
  }

  if (!res.ok) {
    return json({ ok: false, error: 'analytics answered ' + res.status }, 502, 30);
  }

  let payload;
  try {
    payload = await res.json();
  } catch (e) {
    return json({ ok: false, error: 'analytics sent something unreadable' }, 502, 30);
  }

  if (payload.errors && payload.errors.length) {
    return json({ ok: false, error: String(payload.errors[0].message || 'analytics error') }, 502, 30);
  }

  const accountRow = ((payload.data || {}).viewer || {}).accounts;
  const row = Array.isArray(accountRow) ? accountRow[0] : null;
  const totals = (row && row.totals && row.totals[0]) || null;

  return json({
    ok: true,
    from: iso(from),
    to: iso(to),
    pageviews: totals ? totals.count : 0,
    visits: totals && totals.sum ? totals.sum.visits : 0,
    countries: ((row && row.countries) || []).map(function (c) {
      return { name: (c.dimensions || {}).countryName || '—', pageviews: c.count };
    }).sort(function (a, b) { return b.pageviews - a.pageviews; }).slice(0, 8)
  }, 200, 300);
}
