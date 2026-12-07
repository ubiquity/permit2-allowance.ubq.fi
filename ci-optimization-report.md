# CI optimization

## Checklist

- [x] Read the repository guidance, workflows, and scripts they call. Record the baseline.
- [x] Gate Build, Cypress, Jest, Knip and Empty String Check on changed paths.
- [x] Scope deploy and release work, remove duplicate push verification, and configure timeouts and caching.
- [ ] Run local validation and record examples, savings, and owner follow-up.

## Baseline inventory

The checkout starts at `6e098c5` on `development`. The repository has no `AGENTS.md` or separate CI guide. The README lists the Bun commands for Cypress and Jest. There were no local composite actions. The workflows call the repository's build and server scripts, npm scripts in `package.json`, and the Knip and empty string scripts under `.github/`.

Job times use public GitHub Actions job start and finish timestamps (queue time excluded). The latest 30 runs included five Build jobs, three each for Conventional Commits, Spell Check and Deno Deploy, two each for Jest, Knip and Empty String Check, and five Cypress jobs called in the table below. Supplemental endpoints provided Release Please and one Knip reporter failure.

| Workflow file | Original triggers | Original job and runner | Verification or operation | Approximate runner time per executed job |
| --- | --- | --- | --- | --- |
| `build.yml` | Every push, pull request, manual | `build`, Ubuntu 22.04 | Install with Deno, build static assets, upload the `static` artifact | 14 s median (13–18 s) |
| `conventional-commits.yml` | Every push | `Conventional Commits`, Ubuntu latest | Install the external action's tooling and validate the latest commit message in the push | 27 s median (23–28 s) |
| `cspell.yml` | Every push | `Check for spelling errors`, Ubuntu latest | Install locked Bun dependencies and run the repository's spelling scan | 23 s median (22–27 s) |
| `cypress-testing.yml` | Build completion, manual | `cypress-run`, Ubuntu latest | Build and serve the frontend, run the Cypress browser suite, upload screenshots and videos on failure | 12 s median to fail (10–12 s). No successful run in public history. Estimate 1–3 min for a complete cold run. |
| `deno-deploy.yml` | Push except `dist/**` branches, manual | `deploy / Deno Deploy`, Ubuntu 22.04 in the reusable workflow | Build and package the app, deploy to Deno and verify its URL/assets | 76 s median (71–113 s) |
| `jest-testing.yml` | Pull request, manual | `testing`, Ubuntu latest | Install locked Bun dependencies, run all Jest tests with coverage, append the test dashboard | 29 s observed in both jobs |
| `knip-reporter.yml` | Knip completion | `knip-reporter`, Ubuntu latest | Download the Knip artifact and publish findings as a pull request comment and annotations for non-successful runs | 5 s in the observed reporter failure, 0 s when skipped. Estimate 10–30 s to publish findings. |
| `knip.yml` | Pull request | `run-knip`, Ubuntu latest | Analyze unused code/dependencies, then emit JSON and upload findings on failure | 23 s observed in both jobs |
| `no-empty-strings.yml` | Pull request opened, synchronized, reopened | `check-for-empty-strings`, Ubuntu latest | Scan added lines of TypeScript in the PR diff and report empty string violations as annotations and a failed check | 20 s median (19–21 s) |
| `release-please.yml` | Push to `main`, manual | `release-please`, Ubuntu latest | Manage the release pull request and publish releases for `main` | 17 s in the one historical job |

Public sources from the [Actions runs API](https://api.github.com/repos/ubiquity/permit2-allowance.ubq.fi/actions/runs?per_page=30), [the release job](https://api.github.com/repos/ubiquity/permit2-allowance.ubq.fi/actions/runs/24022835602/jobs) and [the reporter job](https://api.github.com/repos/ubiquity/permit2-allowance.ubq.fi/actions/runs/25046946800/jobs).
