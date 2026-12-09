# Contributing

Thank you for your interest in contributing to this module. This guide explains how to raise issues and propose changes.

## Ownership and contact

This repository is maintained by the [Engineering Experience](https://github.com/orgs/nhs-england-tools/teams/engineering-experience) team at NHS England, as listed in [CODEOWNERS](../.github/CODEOWNERS). Contact the maintainers by raising a GitHub issue.

## Reporting issues

Use the [issue templates](https://github.com/nhs-england-tools/terraform-aws-s3-to-splunk-upload/issues/new/choose) to raise a support request, feature request or bug report. Include enough detail to reproduce the problem, such as the module version, Terraform and AWS provider versions, and the relevant configuration with any secrets removed.

**Do not report security vulnerabilities in public issues.** Follow the [security policy](../.github/SECURITY.md) instead.

## Proposing changes

1. Fork the repository (or create a branch if you have write access).
2. Create a branch from `main` with a descriptive name.
3. Make your changes, keeping each pull request focused on a single concern.
4. Add or update tests and documentation where relevant.
5. Run the checks described below.
6. Open a pull request against `main` and complete the pull request template.

Pull requests are reviewed by the code owners and must pass the CI/CD pipeline before they can be merged.

## Development setup

Install and configure the toolchain:

```shell
make config
make dependencies
```

Python dependencies are managed with [Poetry](https://python-poetry.org/).

## Running tests and checks

```shell
make test-unit       # run the lambda unit tests with pytest
make test-coverage   # run the unit tests with coverage reporting
make githooks-run    # run the pre-commit hooks (secret scan, file, Markdown and Terraform format)
```

You can also run the unit tests directly with `poetry run pytest`.

## Coding standards

- Python code is formatted with [Black](https://black.readthedocs.io/).
- Terraform code should pass `terraform fmt` and the repository's Terraform lint checks.
- Follow the settings in [.editorconfig](../.editorconfig).
- Third-party GitHub Actions must be pinned to a full commit SHA with the version tag in a trailing comment.

## Commit messages

Write clear, imperative commit messages that explain why a change was made. Prefer [Conventional Commits](https://www.conventionalcommits.org/) (for example `fix(lambda): handle empty log files`) and reference any related issue.

## Sensitive information

Never commit secrets, credentials, personal data (PII/PID) or internal-only information. The repository runs a secret scan on every commit and in CI.
