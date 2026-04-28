# portfolio-infra-gcp

The infra and DevSecOps stuff behind [jelilahounou.com](https://jelilahounou.com).

The app code stays private — this repo is the public part: Terraform, GitHub Actions, and a small security automation pipeline I built to keep my own alerts under control.

I'm a DevOps engineer. The reason this repo exists is so people can actually look at how I build and operate things, not just read it on a CV.

---

## What's running

A single GCE `e2-small` on Debian 12, behind a Dokploy install that handles HTTPS, deploys, and rollbacks. Postgres in a container next to the app. Boring, on purpose.

```mermaid
flowchart LR
    Dev[git push] --> GH[GitHub Actions]
    GH -->|deploy via API| Dokploy
    Dokploy -->|docker compose| VM[GCE e2-small]
    VM -.-> Internet
    GH -->|7am UTC| Digest[security-digest]
    Digest -->|Groq Llama 3.3| Issue[GitHub issue]
    Digest -->|GraphQL| Linear
    Sync[alert-sync, every 6h] --> Linear
```

Stack:

- **Terraform 1.9** with the `hashicorp/google` provider for VPC + firewall + GCE
- **Dokploy** as the PaaS layer (rollback, HTTPS, env config)
- **GitHub Actions** for CI and the security pipeline
- **Checkov** + **TFLint** to lint the Terraform on PR
- **CodeQL** because it's free on public repos and catches things in the GitHub Actions YAML I would otherwise miss
- **Groq (Llama 3.3 70B)** for the daily security summary — turns CodeQL rule IDs into "here's what an attacker could actually do"
- **Linear** as the ticketing layer, auto-synced with GitHub alert state

---

## Repo layout

```
terraform/                  GCP infra — VPC, firewall, GCE instance
  main.tf                   provider + version pins
  network.tf                VPC + subnet + firewall rules
  compute.tf                GCE instance + SSH metadata
  variables.tf              all inputs, no hardcoded values
  output.tf                 public IP + a ready-to-paste ssh command
  terraform.tfvars.example  copy this, fill in your project ID

.github/
  workflows/
    terraform.yml           fmt + validate + tflint on PR
    checkov.yml             IaC security scan, uploads SARIF
    codeql.yml              GitHub Actions security scan
    security-digest.yml     runs the digest script
    security-alert-sync.yml closes Linear tickets when GitHub resolves an alert
  scripts/
    security-digest.sh      the actual logic — env-var driven, fork-friendly
  dependabot.yml

docs/
  architecture.md           why I picked this stack, what I rejected, what I'd do differently
```

---

## Running the Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# edit it — at minimum: project_id, ssh_user

terraform init
terraform plan
terraform apply
```

Outputs include the public IP and a ready-to-paste `ssh` command. Nothing fancy.

---

## The security automation pipeline

This is the part I'm proudest of. The problem it solves:

GitHub gives you Dependabot + CodeQL alerts. Across 10 repos that's 10 inboxes, no triage discipline, and nothing closes the loop with whatever tracker you actually use. So most days you just... ignore them.

What `security-digest.sh` does:

1. Lists my active repos via `gh repo list`
2. Pulls open CodeQL + Dependabot alerts from each
3. Sends the JSON to Groq's Llama 3.3 with a "talk to a DevOps engineer" prompt
4. Files **one** GitHub issue with the AI summary — readable on a phone with coffee
5. Creates one Linear ticket per finding, with a hidden `<!-- alert-ref:... -->` tag in the description
6. A separate workflow runs every 6h and auto-closes Linear tickets when the GitHub alert is resolved

Cost: about $0.002 per digest. Time it saves me weekly: 30+ minutes I'd otherwise spend ignoring emails.

The script is environment-variable driven — no hardcoded repo names. By default it scans the repo it runs in, so a fork works without edits.

Configure it via:

| Variable / Secret | Purpose | Optional? |
|---|---|---|
| `vars.LINEAR_TEAM_KEY` | which Linear team to file under | yes (skips Linear if absent) |
| `secrets.GROQ_API_KEY` | enables the AI summary | yes (falls back to raw alert list) |
| `secrets.LINEAR_API_KEY` | enables ticket creation | yes |

---

## Why these choices

The short version is in [docs/architecture.md](docs/architecture.md). Includes what I rejected (Vercel, k8s, e2-micro) and what I'd do differently with a bigger budget.

---

## What's not in here yet

- **Ansible** — I have a playbook but it has hardcoded password salts and bcrypt hashes. Need to rotate everything and move to Ansible Vault before going public.
- **Monitoring** — Prometheus + Grafana planned. Not a priority right now.
- **Backups** — currently a manual `pg_dump` cron, want to push to GCS with rotation.
- **Multi-environment** — single VM, no staging. Acceptable trade-off for a portfolio.

---

## License

MIT — see [LICENSE](LICENSE). Take whatever's useful.
