# Configuration

## Resolution order

The first readable file wins:

1. `RAG_CONFIG` environment variable (absolute path)
2. `config.json` in the same directory as the `.app`
3. `config.json` inside `Contents/Resources` (baked at build time)

This lets you ship one app and override it per machine without re-signing.

## Schema

```json
{
  "baseURL": "https://address.333186.xyz",
  "startPath": "/zh-CN/",
  "hideIPRegion": false,
  "ipRegionFallback": true
}
```

| Key | Type | Default | Notes |
| --- | --- | --- | --- |
| `baseURL` | string | `https://address.333186.xyz` | Backend origin. No trailing slash required. |
| `startPath` | string | `/zh-CN/` | UI language/path: `/zh-CN/`, `/en/`, `/ja/`, `/ko/`, … |
| `hideIPRegion` | boolean | `false` | Hides the upstream IP panel with CSS. |
| `ipRegionFallback` | boolean | `true` | Client-side IP resolver + request rewrite. |

Unknown keys are ignored. Invalid JSON falls back to the next candidate.

## Scenarios

### Public demo instance

```json
{ "baseURL": "https://address.333186.xyz", "startPath": "/zh-CN/",
  "hideIPRegion": false, "ipRegionFallback": true }
```

### Self-hosted backend

```json
{ "baseURL": "http://127.0.0.1:8787", "startPath": "/zh-CN/",
  "hideIPRegion": false, "ipRegionFallback": true }
```

With a local host the app starts `deploy/docker-compose.yml` and waits for `/api/v1/ready`. If you already run the stack elsewhere, point `baseURL` at that host and keep the app out of the way.

### Minimal UI (no IP panel)

```json
{ "baseURL": "https://address.333186.xyz", "startPath": "/en/",
  "hideIPRegion": true, "ipRegionFallback": false }
```

### Per-machine override without touching the bundle

```bash
RAG_CONFIG="$HOME/.config/rag/config.json" open dist/真实地址生成器.app
```

or simply drop a `config.json` next to the app:

```
dist/
├── 真实地址生成器.app
└── config.json
```

## Environment variables

| Variable | Purpose |
| --- | --- |
| `RAG_CONFIG` | Absolute path to a config file |
| `RAG_DEBUG` | `1` enables the script-message log at `/tmp/ipregion-debug.log` |
| `RAG_DEPLOY_DIR` | Overrides the directory containing `docker-compose.yml` |

## Local stack

`deploy/docker-compose.yml` runs the upstream API, Postgres and worker on port `8787`. Data import is driven by the upstream image; this repository intentionally does not ship address data.
