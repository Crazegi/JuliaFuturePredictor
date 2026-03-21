# Security Policy

## Supported Versions

Security fixes are provided for the latest `main` branch and the latest tagged release.

## Security Automation

This repository is configured with automated security checks:

1. Dependabot updates: `.github/dependabot.yml` (daily checks for GitHub Actions and Python dependencies).
2. CodeQL scanning: `.github/workflows/codeql.yml`.
3. Snyk scanning: `.github/workflows/snyk.yml`.

Repository settings to enable in GitHub:

1. Enable Dependabot alerts.
2. Enable Dependabot security updates.
3. Add repository secret `SNYK_TOKEN` so Snyk workflows run.
4. Branch protection for `main`: enable "Require signed commits".

## Commit Signing

Project default is signed commits and tags.

Local git config (already enabled in this repository):

```bash
git config --local gpg.format ssh
git config --local commit.gpgsign true
git config --local tag.gpgSign true
```

You must also configure your signing key:

```bash
git config --local user.signingkey <your_public_ssh_signing_key>
```

Without `user.signingkey`, signed commit creation will fail.

## Reporting a Vulnerability

If you discover a security issue, do not open a public issue first.

1. Email: crazegi.contact@gmail.com
2. Include:
   - Description of the vulnerability
   - Steps to reproduce
   - Affected files or commands
   - Potential impact
3. You will receive an acknowledgement within 72 hours.

## Disclosure Process

1. We confirm and triage the report.
2. We work on a fix and coordinate disclosure timing.
3. We publish a patched release and credit the reporter (if desired).
