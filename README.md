# portfolio-infra-gcp

GCP infrastructure-as-code and DevSecOps automation behind [jelilahounou.com](https://jelilahounou.com).

The application code lives in a private repo. This repo holds the **public-facing infra layer**: Terraform, CI/CD workflows, and the security automation pipeline.

---

## Architecture

```mermaid
flowchart LR
    Dev[Developer] -->|git push| GH[GitHub Actions]
    GH -->|deploy via API| Dokploy
    Dokploy -->|docker compose| VM[GCE e2-small]
    VM -.->|reverse proxy| Internet
    GH -->|daily 7am UTC| Digest[Security Digest Bot]
    Digest -->|Groq LLM| Issue[GitHub Issue]
    Digest -->|GraphQL| Linear[Linear Tickets]
    Sync[Alert Sync] -->|6h cron| Linear
```

- **Compute**: 1× GCE `e2-small` (Debian 12), Dokploy-managed
- **Network**: dedicated VPC + subnet, firewall rules scoped via tags
- **Reverse proxy**: Traefik (managed by Dokploy)
- **DB**: PostgreSQL containerized, persistent volume

---

## Stack

| Layer | Tool |
|---|---|
| IaC | Terraform 1.9 + `hashicorp/google` provider |
| Config mgmt | Ansible (private — secrets to rotate before publishing) |
| PaaS | [Dokploy](https://dokploy.com) on Hetzner→GCP |
| CI | GitHub Actions |
| IaC scan | Checkov + TFLint |
| Code scan | CodeQL (free on public) |
| AI security digest | Groq (Llama 3.3 70B) |
| Ticketing | Linear (via GraphQL API) |

---

## Repo layout

```
.
├── terraform/                  # GCP infra (VPC, firewall, GCE instance)
│   ├── main.tf                 # provider + version constraints
│   ├── network.tf              # VPC + subnet + firewall rules
│   ├── compute.tf              # GCE instance + SSH metadata
│   ├── variables.tf            # all inputs
│   ├── output.tf               # public IP, ssh command
│   └── terraform.tfvars.example
├── .github/
│   ├── workflows/
│   │   ├── terraform.yml       # fmt + validate + tflint on PR
│   │   ├── checkov.yml         # IaC security scan + SARIF upload
│   │   ├── codeql.yml          # GitHub Actions security scan
│   │   ├── security-digest.yml # daily digest (manual dispatch on public)
│   │   └── security-alert-sync.yml
│   ├── scripts/
│   │   └── security-digest.sh  # cross-repo alert aggregator + Groq summary
│   └── dependabot.yml
├── .coderabbit.yaml            # AI code review config
└── docs/
    └── architecture.md
```

---

## Quick start (Terraform)

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars with your project_id, ssh_user, etc.

terraform init
terraform plan
terraform apply
```

Outputs include `server_ip` and a ready-to-paste `ssh_command`.

---

## Security tooling

The `security-digest.sh` script aggregates security alerts across the repos of an owner:

1. Lists active repos via `gh repo list`
2. Pulls **CodeQL** + **Dependabot** alerts from each
3. Sends the JSON to **Groq's Llama 3.3 70B** with a DevOps-tone prompt
4. Files a single daily GitHub issue with the AI-generated summary
5. Creates one Linear ticket per finding (severity → priority mapping)
6. A separate `security-alert-sync` workflow auto-closes Linear tickets when the GitHub alert is resolved

**Configuration** (repo settings):
- `vars.LINEAR_TEAM_KEY` — Linear team key (optional, skips Linear if absent)
- `secrets.GROQ_API_KEY` — enables AI summary (falls back to raw alert list)
- `secrets.LINEAR_API_KEY` — enables Linear ticket creation

By default everything scans the repo it runs in — fork-friendly, no hardcoded targets.

---

## Why these choices

See [docs/architecture.md](docs/architecture.md) for the rationale behind each major decision (PaaS choice, VM sizing, firewall model, observability).

---

## License

MIT — see [LICENSE](LICENSE).
