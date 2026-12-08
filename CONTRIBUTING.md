# Contributing

## Setup

Run `nix develop` (or `direnv allow`). It provides GraalVM CE 25 and [hyperfine](https://github.com/sharkdp/hyperfine), and installs the git hooks. `./gradlew` downloads Gradle.

## Build and test

| Command | Purpose |
|---|---|
| `./gradlew check` | unit tests and in-process integration tests |
| `./gradlew :cli:check` | unit tests only |
| `./gradlew -Pnative check` | build `modules/cli/build/native/nativeCompile/ajmx` and run the integration tests against it |
| `./gradlew -Pnative :it:test -Pajmx.test.java=/path/to/jdk8/bin/java` | run the integration tests of the native binary against another target JDK |
| `./gradlew -Pnative :it:perfTest` | check the native binary's memory, batch scaling and startup time against fixed limits, as CI does. Needs `/usr/bin/time` (GNU time on Linux) |
| `./gradlew spotlessApply` | format Java and order the members of each type |
| `nix fmt` | format Nix |
| `nix build` | build the Nix package into `result/bin/ajmx` |
| `nix flake check` | build the Nix package and run the git hooks over every tracked file, as CI does |

The integration tests live in `modules/it` and attach to `ajmxtest.TestTarget` (compiled for Java 8). `-Pajmx.test.java` selects the JDK that runs it.

### Docs site

The docs site in `docs/` is built with [ox-content](https://github.com/ubugeeei-prod/ox-content). `nix develop .#docs` (or `direnv allow` in `docs/`) provides Node.js and pnpm. Run these in `docs/`:

| Command | Purpose |
|---|---|
| `pnpm install` | install the dependencies |
| `pnpm dev` | serve the site and reload on changes |
| `pnpm build` | build the site into `docs/dist` |

pnpm in nixpkgs lags behind, so `nix/pnpm.nix` installs the official release binaries at the version of `packageManager` in `docs/package.json`. Every Monday, `pnpm.yml` opens a pull request that moves it to the newest release that is 7 days old. To move to another version now, run `gh workflow run pnpm.yml --ref main -f version=<version>`.

## Rules

- `./gradlew check` fails on unformatted code, including members out of the order set in `build.gradle.kts`, and on any javac (`-Xlint:all -Werror`) or Error Prone warning.
- `./gradlew spotlessApply` moves overloads with different visibilities apart, which Error Prone's `UngroupedOverloads` rejects. Give them different names.
- The `gitleaks` hook checks the staged changes of each commit. CI checks every commit with `gitleaks git`, so a secret that a later commit removes still fails the `checks` jobs.
- Commit messages follow Conventional Commits, checked by the `commit-msg` hook.
- Name branches `<type>/<slug>` after the Conventional Commits type. `labeler.yml` labels the pull request by it, and the label picks its section of the release notes in `.github/release.yml`.
- When the CLI's behavior changes, update `docs/content` and `skills/ajmx/SKILL.md` with it. `README.md` holds only the overview, the install commands, usage examples and links to the docs site, so update it only when one of those changes.
- A macOS binary built in `nix develop` links libz from `/nix/store`. Use it locally only; release binaries are built by GitHub Actions.
- After changing a dependency, a plugin or the Gradle wrapper version, regenerate `nix/deps.json` with `$(nix build --no-link --print-out-paths .#ajmx.mitmCache.updateScript)`. On Dependabot pull requests, `gradle-deps.yml` commits it, which needs a `GH_PAT` Dependabot secret that can push to this repository.

## Proposing a change

Open an issue before you start on a new feature or a change in behavior, with the commands you ran and the output you expected. A small fix, such as a typo, can go straight to a pull request.

A pull request:

- references its issue (`Closes #N`), if it has one.
- adds tests when it changes behavior. A bug fix adds a test that reproduces the bug.
- passes `./gradlew check`.
- has a Conventional Commits title. Pull requests are squash-merged, so the title becomes the commit on `main`.

## Release

Merge the release pull request that [tagpr](https://github.com/Songmu/tagpr) keeps open, after approving its checks. Label it `tagpr:minor` or `tagpr:major` for more than a patch release. `build.yml` then tags `vX.Y.Z`, publishes the attested binaries and `install.sh` as a GitHub release, updates `Formula/ajmx.rb` in [yagipass/homebrew-tap](https://github.com/yagipass/homebrew-tap), and deploys the docs site to Cloudflare Workers. tagpr writes the version in `gradle.properties` and `nix/ajmx.nix`, so do not edit it by hand.

To publish the docs site without a release, such as after a fix to `docs/content` alone, run `gh workflow run docs-deploy.yml --ref main`. It deploys the docs on `main`, so check first that they describe no behavior that is not released yet.

Updating the tap runs in the `Homebrew` environment with `HOMEBREW_TAP_TOKEN`, a token that can push to it. The docs deploy runs in the `Cloudflare` environment with `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.

The `checks` jobs of runs on `main` push the `ajmx` package and its Gradle dependencies to [ajmx.cachix.org](https://app.cachix.org/cache/ajmx), so a release is in the cache before it is tagged. They run in the `Cachix` environment, and only their last step gets its secret `CACHIX_AUTH_TOKEN`. Runs on other refs, such as pull requests, only pull from the cache.

`install.sh` is generated by [insmith](https://github.com/Songmu/insmith). Do not edit it. Regenerate it when the release file names or `build.yml` change:

```sh
go run github.com/Songmu/insmith/cmd/insmith@v0.0.4 \
  --name ajmx \
  --asset-pattern '{name}-{os}-{arch}' \
  --checksum-pattern '{name}-{os}-{arch}.sha256' \
  --workflow build.yml \
  -w
```

## Repository settings

The repository settings, labels, rulesets, environments and Actions permissions are managed with [gh-infra](https://github.com/babarot/gh-infra) in `.github/infra.yml`. To change them, edit the file, review the difference with `gh infra plan .github/infra.yml`, and apply it with `gh infra apply .github/infra.yml`. Applying needs admin access to the repository.

Secrets are not managed by gh-infra, and it never deletes an environment. Do those in the repository settings on GitHub.

`pnpm.yml` opens its pull requests as a GitHub App, so that CI runs on them. It runs in the `Update` environment, which needs the secrets `UPDATE_APP_CLIENT_ID` and `UPDATE_APP_PRIVATE_KEY`: the client ID and a private key of a GitHub App installed on this repository with read and write access to contents and pull requests.
