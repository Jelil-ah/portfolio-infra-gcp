# Architecture decisions

## Why Dokploy over raw Docker / k8s / Vercel?

**Vercel** would be the obvious choice for a Next.js portfolio. Rejected because:
- the admin panel needs a persistent PostgreSQL with a dedicated volume — Vercel pushes serverless DB add-ons that bill per query
- I want to demo IaC and SSH-into-a-real-server skills, which serverless hides

**Raw Docker on a VM** works but lacks a one-click rollback, app reconfiguration UI, and HTTPS automation. I'd end up rebuilding what Dokploy already provides.

**k8s** is overkill for a single-instance portfolio. The operational tax outweighs the showcase value.

**Dokploy** sits at the right level: PaaS-like UX, runs on a VM I own, supports the full stack (web + db + reverse proxy), and the API exposes deploys for CI integration.

---

## Why GCP e2-small?

| Tier | Cost | RAM | Why not |
|---|---|---|---|
| `e2-micro` | ~free | 1 GB | OOM during Next.js build with Prisma |
| **`e2-small`** | ~$13/mo | 2 GB | Right balance for build + 2 containers |
| `e2-medium` | ~$25/mo | 4 GB | Headroom not needed for current load |

GCP over Hetzner originally for Free Tier credits during prototyping. e2-small is the smallest tier that survives `npm run build` + Prisma generate + Postgres + Traefik concurrently.

---

## Network model

Dedicated VPC instead of GCP's default network because:
- explicit control over CIDR, subnets, firewall rules
- portable across projects (the same `terraform apply` works in any GCP project)
- firewall rules attach via **tags**, not IPs — instance recreation doesn't break rules

Firewall surface:
- `tcp/22` — SSH from anywhere (public-key auth only, password disabled in `cloud-init`)
- `tcp/80,443` — HTTP(S) terminated by Traefik
- `tcp/8080` — Dokploy admin UI (would tighten to `source_ranges = [my_ip/32]` in production)

---

## Why this security automation pipeline?

GitHub gives you Dependabot + CodeQL alerts but the UX dies at scale:
- alerts split across 10+ repos
- email noise, no triage discipline
- nothing closes the loop with the project tracker

The `security-digest` bot solves three pain points:

1. **Aggregation** — one daily issue across all my repos, not 10 inboxes
2. **Translation** — Groq's Llama 3.3 turns CodeQL rule IDs into "what an attacker could actually do" — readable on a phone over coffee
3. **Closing the loop** — every alert becomes a Linear ticket with a hidden `<!-- alert-ref:... -->` tag; the sync workflow auto-closes tickets when GitHub resolves the alert

Cost: ~$0.002 per digest (Groq is cheap). Time saved per week: 30+ minutes of manual triage.

---

## What's NOT in this repo (yet)

- **Ansible playbook** — contains hardcoded password salts and bcrypt hashes that need rotation before going public
- **Dokploy config** — managed via the Dokploy UI, not yet IaC'd
- **Monitoring** — Prometheus + Grafana planned (Skilljar Snowflake → Adobe pipeline is the priority)
- **Backup automation** — currently manual `pg_dump` cron, will move to GCS bucket with rotation

---

## Trade-offs accepted

- **Single point of failure** — one VM, no HA. Acceptable for a portfolio. Multi-AZ is a 5x cost increase for 0 user-visible benefit at this scale.
- **Self-managed Postgres** — no auto-failover, no point-in-time recovery. Trade for cost and full control. Backups handled offline.
- **No staging environment** — `terraform apply` against prod, deploy via Dokploy. Acceptable because rollback is one click.
