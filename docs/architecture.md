# Why this stack

I'm writing this for someone who's about to inherit infrastructure from me, or who's evaluating whether I think clearly about trade-offs. Not for SEO.

---

## Why Dokploy and not Vercel / raw Docker / k8s

**Vercel** is the obvious move for a Next.js portfolio. I rejected it because:

- the admin panel needs persistent Postgres with a real volume — Vercel's serverless DB add-ons bill per query and I don't want that surprise on my credit card
- I want the showcase to demonstrate I can SSH into a real machine and operate it. Serverless hides exactly the part of the job I want to be evaluated on.

**Raw Docker on a VM** works but I'd end up rebuilding what Dokploy already does: rollback button, env var UI, HTTPS automation. That's not a showcase — that's wheel reinvention.

**k8s** is overkill. One node serving a portfolio doesn't need an orchestrator. The operational tax outweighs the showcase value.

**Dokploy** sits at the right level. PaaS-like UX, runs on a VM I own, supports the full stack (web + db + reverse proxy), and the API exposes deploys for CI integration. It's the smallest tool that solves the problem.

---

## Why e2-small specifically

| Tier | Cost/mo | RAM | Why I rejected it |
|---|---|---|---|
| e2-micro | ~free | 1 GB | OOMs during `next build` with Prisma generate |
| **e2-small** | ~$13 | 2 GB | Fits build + 2 containers with headroom for spikes |
| e2-medium | ~$25 | 4 GB | Headroom I don't need at this load |

I started on the free tier (e2-micro), got OOM-killed during a build, sized up. Reactive, not premature. Same logic I'd apply at work.

GCP over Hetzner because I had Free Tier credits during prototyping. If I were starting today, Hetzner would be cheaper for this workload — but the migration cost outweighs the savings while the credits are running.

---

## Network model

Dedicated VPC instead of GCP's default network. Reasons:

- explicit control over CIDR — the default network's `10.128.0.0/9` is too greedy if I ever peer with another project
- portable: the same `terraform apply` works in any GCP project I drop the `tfvars` into
- firewall rules attach via **tags**, not by IP — recreating the instance doesn't break the rules

Firewall rules I currently allow:

- `tcp/22` — SSH from `0.0.0.0/0`. Public-key auth only, password login disabled at the OS level. In a real production env I'd lock this to my home IP, but for a portfolio that's a maintenance tax I haven't paid.
- `tcp/80, 443` — HTTP(S), terminated by Traefik (managed by Dokploy)
- `tcp/8080` — Dokploy admin UI. Currently open. **This is wrong** — should be tunneled or IP-restricted. On the backlog.

---

## Why I built the security digest

GitHub gives you Dependabot and CodeQL alerts. Across multiple repos the UX falls apart: alert emails everywhere, no triage, no link to the tracker. I was ignoring them.

So I built a small thing:

1. **Aggregate** — one daily issue across all my repos, not one per repo
2. **Translate** — Groq's Llama 3.3 reads the JSON and writes a paragraph in plain English. CodeQL rule IDs become "an attacker can read arbitrary files via path traversal in /api/upload" — readable, actionable.
3. **Close the loop** — every alert becomes a Linear ticket with a hidden `alert-ref` tag. A separate workflow runs every 6h, looks at each open ticket, and asks GitHub if the alert is still open. If GitHub says no, the ticket gets closed automatically.

Numbers:

- ~$0.002 per digest run (Groq's pricing on Llama 3.3 is generous)
- 30+ minutes a week saved
- I actually read the digest, which I wasn't doing with the raw alert emails

The piece I'm most proud of is the bidirectional sync — most homemade alert tools file tickets and never close them, so the tracker fills up with stale findings. That's worse than nothing because it teaches you to ignore the tracker.

---

## Trade-offs I accepted

- **Single VM, no HA.** Acceptable for a portfolio. Multi-AZ is roughly 5x the cost for zero user-visible benefit at this scale. If this had revenue, I'd reconsider.
- **Self-managed Postgres.** No automatic failover, no point-in-time recovery. Manual `pg_dump` to local. Trade for cost and full control. The day I start storing customer data, this changes.
- **No staging environment.** `terraform apply` against prod. Acceptable because rollback is one click in Dokploy. If I shipped breaking schema migrations, this would burn me.
- **Dokploy admin port (8080) open to the internet.** Wrong. On the backlog. Mitigated by strong admin auth, but that's defense in depth I shouldn't be relying on.

---

## What I'd do differently with a bigger budget

- Move state to a GCS bucket with versioning + state locking via a remote backend. Currently local state, which is fine for one engineer but doesn't scale.
- Run Postgres on Cloud SQL with managed backups. Stops being on-call for the database.
- Add Cloudflare in front for DDoS + caching. ~$0/mo, removes the Dokploy admin port problem because everything goes through CF tunnels.
- Real observability: Prometheus + Grafana on a separate small VM, with `node_exporter` + `cadvisor` on the app VM. Currently I find out things broke when the site is down.
