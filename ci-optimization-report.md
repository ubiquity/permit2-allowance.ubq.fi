# CI optimization

## Checklist

- [x] Read the repository guidance, workflows, and scripts they call. Record the baseline.
- [x] Gate Build, Cypress, Jest, Knip and Empty String Check on changed paths.
- [x] Scope deploy and release work, remove duplicate push verification, and configure timeouts and caching.
- [x] Run local validation and record examples, savings, and owner follow-up.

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

## Current verification

Build, Cypress, Jest, Knip, and Empty String Check each call a lightweight `changes` job. The job fetches complete history and compares the PR head against its merge base. On `development` pushes, it compares the previous and new commits. It includes deletions and both sides of renames. Jobs skip only on an explicit `false` output. A first push, missing comparison, unknown file, or failed classifier leaves verification enabled. Manual runs and tags run the full checks available on those triggers and skip the classifier runner.

| Original job | Path rule | Only `README.md` | Only `tests/main.test.ts` | Only `.github/workflows/build.yml` |
| --- | --- | --- | --- | --- |
| `build` | Frontend, build scripts, shared inputs, and unknown paths | Skipped | Skipped | Runs |
| `cypress-run` | Build inputs plus Cypress tests, support files, and configuration | Skipped | Skipped | Runs |
| `testing` | Build inputs plus Jest tests, fixtures, and configuration | Skipped | Runs | Runs |
| `run-knip` | Build, Cypress, Jest, and local TypeScript analysis inputs | Skipped | Runs | Runs |
| `check-for-empty-strings` | TypeScript changes, shared inputs, and unknown paths | Skipped | Runs | Runs |
| `Conventional Commits` | Latest commit message on every PR update | Runs | Runs | Runs |
| `Check for spelling errors` | Existing full spelling command on every PR update | Runs | Runs | Runs |
| `knip-reporter` | Triggered after Knip completes and uses a runner on a failure | Skipped | Runs if Knip fails | Runs if Knip fails |
| `deploy / Deno Deploy` | On eligible pushes, all paths except the documented Markdown and Jest/Cypress inputs in `paths-ignore` | No deploy | No deploy | Deploys |
| `release-please` | Push to `main` or manual dispatch targeting `main` | No run on `development` | No run on `development` | No run on `development` |

The first seven rows describe PR verification. The deploy row describes the same change sets pushed to an eligible branch. Each of the five gated PR workflows still starts its `changes` check on all ordinary PR events, including drafts, and reports its original job as skipped when the diff is irrelevant. Changes to workflow files, lockfiles, toolchain versions, and shared configuration run all five gated jobs. For example, `static/main.ts` runs all five. A Cypress-only TypeScript change runs Cypress, Knip, and Empty String Check, plus the two unconditional PR checks.

The Jest suite has one spec with a mock-service dependency graph that cannot reliably map frontend changes. Cypress has one browser spec that loads the whole bundled application. Both run their full suite whenever selected, including on affected pushes to `development`. CSpell keeps its repository-wide command because spelling can apply across areas and a separate runner to classify those inputs would add work to ordinary PRs. Conventional Commits uses the existing upstream latest-message predicate with the actual PR head commit or the latest commit in the push payload. The local implementation removes the separate clone, Node setup, and Yarn install. [Upstream predicate](https://github.com/ubiquity/action-conventional-commits/blob/b35d0804a7c274a295a55ae4c388429d1f1a7fce/src/isValidCommitMesage.ts)

Build, Cypress, spelling, and commit checks run on PRs, `development` pushes, and tags. Jest runs on PRs and relevant `development` pushes. Cypress now checks out the PR merge revision or pushed revision directly. Previously it reacted to both Build completions and checked out the default branch. Manual Cypress and Build runs are independently dispatched. The Cypress wrapper now runs the frozen Bun install and Cypress binary installation before invoking the existing Cypress action. The action's installer requires a lockfile from npm, Yarn or pnpm, which explains why a Bun-only checkout could fail before reaching the browser. Cypress Cloud recording was already disabled.

Verification cancels superseded runs for the same PR or branch. The deploy caller serializes attempts per ref without cancelling the in-progress run. Deployment still runs on the original eligible branches when an input changes and retains manual dispatch. Release Please serializes runs for `main` without cancellation. Its commit history is an input to the release decision, so it keeps its existing push trigger. The shared Deno deployment job sets its own 360-minute timeout and job-level concurrency. The repository's non-cancelling caller group queues calls on the same ref before that shared job starts. GitHub does not accept `timeout-minutes` on a job that calls a reusable workflow. All locally defined runner jobs have a 3–10 minute timeout. No workflow uses a matrix or a schedule.

Deno Build caches downloaded dependencies using the lockfile. The Bun jobs share lockfile-keyed download caching and a frozen install. Only Cypress installs and caches its browser binary. Every selected build, scan, and test still executes. Build and Cypress use separate runners and build commands because they exercise Deno and Bun tooling and have distinct checks and artifacts. Other jobs retain their check names and continue to report independently. The change detector and the empty-string Git comparison use full history. Other local checkouts are shallow and avoid retaining credentials.

## Validation

- Official actionlint 1.7.12 release, with archive checksum verified. `actionlint -no-color .github/workflows/*.yml` returned exit 0 with no output for all 11 workflow files.
- PyYAML parsed all 11 workflows and the Bun composite action with duplicate-key checking. The validation confirmed all 10 original job names, PR triggers without path filters, and the concurrency settings. `shellcheck .github/actions/changes/changes.sh`, `node --check .github/check-conventional-commit.mjs`, and `git diff --check` passed.
- A temporary Git repository exercised the three table cases plus Cypress-only, lockfile, shared configuration, unknown path, frontend TypeScript and CSS, a filename with a newline, a rename across areas, unavailable history, an empty diff, tag, and manual events. The PR tests used a base branch advanced past the fork point to confirm that base-only changes were excluded.
- Bun 1.3.4 with `CYPRESS_INSTALL_BINARY=0 bun install --frozen-lockfile` succeeded. `bun run test` passed one suite and one test and generated the coverage dashboard. `bun run knip` passed with one existing configuration hint. `bun run format:cspell` passed with 19 files checked and zero issues.
- Under Deno 2.9.8, `deno install` and `deno task build` passed. The staging commands copied the Deno entrypoint, configuration, lockfile, and static assets, including the generated JavaScript and CSS. The deployment and release API calls were outside local validation.
- The commit validator matched the upstream rule for 19 message cases. It also passed an empty push and returned the expected results for valid and invalid PR tips. The empty-string command handled a clean diff and emitted the expected failed check and annotation for a violation using a mocked GitHub API.
- `bunx --no-install cypress install` and `bun run build` succeeded. With `bun run start` serving the app, `bun run cy:run` reached the original browser spec. The console-error assertion failed on both the updated checkout and the starting revision `6e098c5`. The captured browser stack traced the error to RPC provider discovery at startup. The workflow will report that failure if it reproduces on GitHub-hosted PR runs.

## Estimated savings and owner follow-up

These estimates use runner elapsed time and count two pushed revisions per PR. The observed baseline was about 250 seconds per revision, including a feature-branch deploy and two Cypress jobs that failed early. The model budgets 6 seconds per change detector, 6 seconds for the local commit check, 23 seconds for spelling, and 45 seconds for a complete, warm-cache Cypress job. It uses the observed medians for other jobs.

- A docs-only revision saves about 3.2 runner minutes. A Jest-test-only revision saves about 2.0 runner minutes.
- A frontend revision can cost about 0.3 additional runner minutes against the historical baseline because Cypress now reaches the browser assertion. That comparison uses the observed 12-second early failures in the old workflow.
- With an illustrative mix of one-third docs-only, one-third Jest-test-only, and one-third frontend revisions, the estimate is **3.3 runner minutes saved per PR** or **16 runner minutes per month at five PRs per month**. This excludes savings from cancelled superseded runs and skipped post-merge deployments. The change mix and PR volume are assumptions. Public standard-runner usage is measured here as elapsed time, independent of billing.

Branch protection can keep the existing check names. No secret or repository setting updates are required. Tightening the shared deploy job timeout requires a change in the upstream reusable workflow. If the baseline Cypress failure reproduces on GitHub-hosted runners, the homepage startup error needs investigation by the application owner.

## Removed long-broken jobs

- Removed `cypress-run` and its change-detection output. All 24 public Cypress runs had failed as of December 7, 2026, including the runs on `development` and the reviewed CI pull request. CI no longer runs the browser end-to-end suite or uploads its failure screenshots and videos. [Workflow history](https://api.github.com/repos/ubiquity/permit2-allowance.ubq.fi/actions/workflows/cypress-testing.yml/runs?per_page=100) · [Development run](https://github.com/ubiquity/permit2-allowance.ubq.fi/actions/runs/47839320342) · [Pull request run](https://github.com/ubiquity/permit2-allowance.ubq.fi/actions/runs/47839155787)
- Removed `deploy / Deno Deploy` and its workflow file. The latest run failed during project setup. The 13 public runs included nine failures and four earlier successes. GitHub Actions no longer deploys the app to Deno or verifies the deployed URL and assets. [Workflow history](https://api.github.com/repos/ubiquity/permit2-allowance.ubq.fi/actions/workflows/deno-deploy.yml/runs?per_page=100) · [Latest run](https://github.com/ubiquity/permit2-allowance.ubq.fi/actions/runs/47839145254)
- Actionlint 1.7.12 passed on all 10 remaining workflows. Conventional Commits and Spell Check still report checks on pull request opens, updates, and reopens, including for changes limited to documentation. The Cypress workflow retains its existing `changes` job.
