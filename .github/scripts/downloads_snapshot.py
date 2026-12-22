#!/usr/bin/env python3
"""Read the release download counters from GitHub and record one snapshot a day.

GitHub keeps a cumulative download_count per release asset. That is the only
honest source of download numbers for this app: no analytics, no tracking in the
APK. Because the counters are cumulative, the daily curve is built here by
keeping one row per day and differencing consecutive rows on the page.

Run by .github/workflows/downloads-snapshot.yml once a day, and by hand with
workflow_dispatch. Writes two files at the repo root:
  downloads.json          - the counters as they are right now
  downloads-history.json  - one row per day, appended, never rewritten
"""
import json
import os
import sys
import urllib.request
from datetime import datetime, timezone

OWNER = 'hemaqq126-cmd'
REPO = 'sakina-v13'
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CURRENT = os.path.join(ROOT, 'downloads.json')
HISTORY = os.path.join(ROOT, 'downloads-history.json')


def api(path):
    url = 'https://api.github.com/repos/%s/%s/%s' % (OWNER, REPO, path)
    req = urllib.request.Request(url, headers={
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'tazkeer-downloads-snapshot',
    })
    token = os.environ.get('GITHUB_TOKEN')
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def main():
    releases = api('releases?per_page=100')
    out = []
    total = 0
    for r in releases:
        assets = [{
            'name': a['name'],
            'downloads': a['download_count'],
            'size': a['size'],
        } for a in r.get('assets', [])]
        s = sum(a['downloads'] for a in assets)
        total += s
        out.append({
            'tag': r['tag_name'],
            'name': r.get('name') or r['tag_name'],
            'published_at': r.get('published_at'),
            'url': r['html_url'],
            'downloads': s,
            'assets': assets,
        })
    out.sort(key=lambda x: x['published_at'] or '', reverse=True)

    now = datetime.now(timezone.utc)
    current = {
        'generated_at': now.strftime('%Y-%m-%dT%H:%M:%SZ'),
        'total': total,
        'releases': out,
    }
    with open(CURRENT, 'w', encoding='utf-8') as f:
        json.dump(current, f, ensure_ascii=False, indent=2)
        f.write('\n')

    history = []
    if os.path.exists(HISTORY):
        try:
            with open(HISTORY, encoding='utf-8') as f:
                history = json.load(f)
        except Exception:
            history = []

    day = now.strftime('%Y-%m-%d')
    row = {
        'date': day,
        'total': total,
        'by_version': {r['tag']: r['downloads'] for r in out},
    }
    # one row per day: a second run on the same day replaces that day's row
    history = [h for h in history if h.get('date') != day]
    history.append(row)
    history.sort(key=lambda h: h['date'])

    with open(HISTORY, 'w', encoding='utf-8') as f:
        json.dump(history, f, ensure_ascii=False, indent=2)
        f.write('\n')

    print('total downloads: %d across %d releases, %d days recorded'
          % (total, len(out), len(history)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
