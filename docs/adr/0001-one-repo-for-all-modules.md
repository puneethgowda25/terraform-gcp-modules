# 1. Keep all modules in one repository

- Date: 2026-12-16
- Status: Accepted

## Context

We are building a library of reusable Terraform modules for Google Cloud, used by our team and by the public. We expect 3-4 modules at first, all maintained by one team, with more added over time.

The modules should share the same standards: file layout, secure defaults, input validation, tests, CI checks and release process.

## Decision

Keep all modules in this repository, one folder per module under `modules/<name>`.

Version each module separately with Git tags of the form `<module>/vX.Y.Z` (for example `gcs-bucket/v1.0.0`), following semantic versioning. Callers pin a module to a tag:

```hcl
source = "git::https://github.com/puneethgowda25/terraform-gcp-modules.git//modules/gcs-bucket?ref=gcs-bucket/v1.0.0"
```

## Alternatives considered

**One repository per module** (for example `terraform-google-gcs-bucket`). The public Terraform Registry requires this layout: one module at the repository root, a repository named `terraform-<provider>-<name>`, and tags of the form `vX.Y.Z`. We did not choose it now because it repeats the CI, documentation and release setup for every module, and a change across several modules becomes several pull requests released in order.

## Consequences

Good:

- One CI pipeline, one set of tool configs and one set of contribution rules apply to every module.
- Standards stay consistent because every module is reviewed in the same place.
- A change that touches several modules is a single pull request.
- Each module still has its own version, so callers upgrade one module without upgrading the others.

Bad:

- Modules cannot be listed on the public Terraform Registry. Callers use the Git source shown above.
- Releases need tooling that understands per-module tags.
- CI must run checks only for the modules that changed, or it slows down as the repository grows.
- Everyone with write access to the repository can change every module.

## When to revisit

Move a module to its own repository if any of these become true:

- It needs to be published on the public Terraform Registry.
- It is owned by a different team that needs its own permissions or reviewers.
- It needs a release schedule the shared process gets in the way of.

Record that move as a new ADR that supersedes this one for the module concerned.
