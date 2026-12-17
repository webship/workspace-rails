<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-rails/1.0.x/assets/logo.svg" alt="Ruby on Rails logo: this plugin supports Ruby on Rails" width="96"></p>

# @webship.co/workspace-rails

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-rails) · [GitHub](https://github.com/webship/workspace-rails) · [Issues](https://github.com/webship/workspace-rails/issues) · [Releases](https://github.com/webship/workspace-rails/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/rails) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Ruby on Rails for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes a Rails
app of the framework's own parts on the official Ruby image; the [step pack for Rails apps](https://github.com/webship/rails-steps)
wired into the testing setup of such a project; and its AI items — two agents, a skill, a command and two prompts for
building and testing Rails apps — each listed in the workspace folder of its kind.

- **The framework's own parts, made at the app's first start:** `rails new` (SQLite), a scaffold of notes (a title and a
  body), the authentication generator, and a few additions of ours (`rails-demo-app.sh`, the step pack's own demo
  script): a root route, a title validation, a "Sign out" button, a confirm on destroy, the mail's links at the app's
  address, its mail to a mail catcher, Secure cookies on https only, secret_key_base from a file, three made-up notes.
  Nothing of `rails new` ships with the plugin.
- **The official Ruby image, by digest:**

  | Rails line | Ruby | Image |
  | --- | --- | --- |
  | 8.1.4.1 (the default) | 4.0.10 | `docker.io/library/ruby@sha256:5ac6b9f959a3356af5fc4f6a80a30106d99fd51785633f8a365be73cbe84e199` |
  | 8.0.5.2 (`--line 8.0.5.2`) | 4.0.10 | the same |

  Rails 8.0 was to run on Ruby 3.4.13, so the two lines covered two Rubies; that image's build tools could not be
  fetched when the plugin was made (Debian's mirror stalled, twice), so both run on Ruby 4.0.10, where both are proven.
- **On DDEV, in DDEV's own web container:** Ruby's programs, library and headers copied in from the official image
  (both are Debian 12; not the rest of `/usr/local`, where DDEV keeps its Node.js), the app started by a daemon, DDEV's
  router sending `https://<name>.ddev.site` to its port 3000. The testing stack runs in the same container, so the step
  pack reaches the app's console there. The build tools the gems need come from Debian's own archive only: DDEV's
  v1.24.7 web image also lists other archives, and PHP's (packages.sury.org) answers "is not signed" there, which fails
  `apt-get update` (a matter of DDEV's image and that archive). Those lists are set aside for that one `apt-get` and put
  back by a trap, even when it fails; signatures are checked as ever. **Elsewhere,** the runtime layer's generic stack
  on the Ruby image.
- **Development by default:** the app's own error pages, and the sign-in rate limit raised to 500 (a suite signs in
  more often than a person). **`--production`** precompiles its assets, runs its jobs in the server (Solid Queue in
  Puma) and keeps the framework's rate limit of 10: never raise it on a public site.
- **Its secret_key_base** is made into `.webship-rails/secret_key_base` (0600), read by the app from that file, never on
  a command line.
- **Memory:** the app's container is capped at 1 GB on every runtime through the core's runtime layer (`rt_memory`,
  core 1.0.60, [webship/workspace#1044](https://github.com/webship/workspace/issues/1044)): DDEV's web container, where
  the app runs on DDEV, and the stack's web container elsewhere (its mail catcher at 128 MB). A person's `memory:` in
  `core/config/plugin.rails.settings.yml` (`web=2g`, say) wins. The gems' C extensions compile at the app's first
  start, not in an image: the app (and its `Gemfile.lock`) is made then, in the project, from rubygems.org. Measured on the
  step pack's demo (512 MB cap): 113 MiB idle, a peak of 217 MiB through its suite on 8.1 (266 MiB on 8.0). The app's
  first start compiles its gems' C extensions, one at a time (`BUNDLE_JOBS=1`, `MAKEFLAGS=-j1`): with Bundler's own
  parallel jobs that went over a 512 MB container.
- **Its database** (SQLite) is the plugin's to back up and restore: see [Its database](#its-database).

The workspace is container-based (DDEV by default): a project is a row like any other, so the row menus the core draws
(start, stop, launch, backup, restore, clone, remove, tests) work on it. It needs Webship Workspace 1.0.60 or newer,
the core with the database hook (webship/workspace#937) and the memory limit (webship/workspace#1044), and says so on an
older one before it makes anything.

## Licence of the framework

Ruby on Rails is MIT, Ruby is BSD-2-Clause or Ruby's own licence. The plugin carries no code of either: the app's first
start installs Rails from rubygems.org.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require rails --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate rails --with-needs    # plugins.rails in settings.yml
bash core/scripts/plugins.sh --install rails                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure rails                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require rails --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page.

| What | Lands in |
| --- | --- |
| `cmd-rails-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `rails-builder`, `rails-tester` | `ai-agents/` |
| The skill `rails-scenarios` | `ai-skills/` |
| The command `/rails-test` | `ai-commands/` |
| The prompts `rails-build-and-test`, `rails-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.

Everything the app does runs in its container, through the container tool the workspace already needs. What the
builder's tools run in the app (a user, a backup) goes through the app's console (`rails-console.sh`: the Ruby read on
its input, `bin/rails runner -`), so no secret is ever on a command line.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-rails-project.sh` | The builder, in the Build list as **Ruby on Rails (web framework)** |
| `scripts/functions/fun-rails.sh` | The bash functions behind it; the names the core's tools look for (`set_rails_users`, `add_rails_users`, `cancel_rails_users`, `testing_configure_rails`) and the database hook (`rails_is_project`, `rails_export_db`, `rails_import_db`, `rails_db_extension`) |
| `scripts/args/arg-rails.sh` | Its argparse; the Build form draws the builder's flags from it |
| `scripts/rails-demo-app.sh` | The app made at its first start (the step pack's own demo script) |
| `scripts/rails-start.sh` | The app's start in its container: made once, production precompiled, its database prepared, then the server |
| `scripts/rails-console.sh` | The app's console: the Ruby on its input run in the app |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Rails here |
| `features/rails.feature`, `features/rails-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

None: the sites this covers have no sign-in, so no account is needed.

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-rails-project.sh notes1 --install                       # Rails 8.1.4.1, development
bash cmd-rails-project.sh notes1 --install --line 8.0.5.2
bash cmd-rails-project.sh notes1 --install --production          # assets precompiled, the framework's rate limit
bash cmd-rails-project.sh notes1 --install --runtime docker --launch
```

| Flag | What it does |
| --- | --- |
| `--line 8.1.4.1` / `--line 8.0.5.2` | The line of Rails (both on Ruby 4.0.10) |
| `--production` | Production: assets precompiled, jobs in the server, the framework's sign-in rate limit of 10 |
| `--install` | Starts it (its first start makes the app and installs its gems: some minutes) and waits for its health check |
| `--runtime ddev` / `docker` / `podman` / `kubernetes` | The container runtime |
| `--launch` | Opens its address in a browser |

The project's folder: `site/` (the app) and `.webship-rails/` (0700): `env.sh` (0600, the app's settings: its line and
environment, its address, its mail catcher, its gems in the project), `secret_key_base` (0600), `line`, the start,
console and app scripts, `gems/`. Read the secret from its file when you need it, and never paste it anywhere else.

### Its database

The row's Backup copies the live SQLite database with SQLite's own backup API, through the app's console, into a
`.sqlite3` file beside the archive. The row's Restore checks the file first:

- **not an SQLite database, or one without the framework's `schema_migrations` and a `users` table: refused**;
- **a database made by newer migrations than this app's: refused**, each with its reason, before anything is changed.

Then it copies the file into the live database the same way (SQLite's backup API writes the whole database at once,
so the server keeps running), and says how many users it holds now.

### Test a project

```bash
bash cmd-tools-testing.sh notes1          # webship-js, the step pack, the app's console and mail catcher, a first feature
bash cmd-tools-testing.sh notes1 --run    # on DDEV; elsewhere run `npx cucumber-js` in the project's folder
```

The testing setup adds `@webship-js/rails-steps` ^2.0.0, its step definitions, the app's address, and its settings: the
app's console (on DDEV `bash /var/www/html/.webship-rails/rails-console.sh` in the web container, where the suite runs;
elsewhere `docker exec -i`, `podman exec -i` or `kubectl exec -i` from this machine), its mail catcher (DDEV's Mailpit,
or the stack's), and its secret_key_base, read at the run from the project's file only to keep it out of the output
(never written into `cucumber.js`). Off DDEV, the core's tests container cannot reach the app's console yet
([webship/workspace#1056](https://github.com/webship/workspace/issues/1056)): run such a suite from this machine.

A scenario reads:

```gherkin
Feature: Notes
  Background:
    Given the web application has a user "editor@example.com"
    And I am signed in to the web application as "editor@example.com"

  Scenario: Made, refused, destroyed after a confirm
    When I create a "note" in the web application with:
      | Title | The quiet garden |
    Then the web application should say "Note was successfully created."
    When I try to create a "note" in the web application with:
      | Title |  |
    Then the web application should show the error "Title can't be blank"
    When I destroy the "note" "The quiet garden" in the web application and confirm
    Then the web application should not list the "note" "The quiet garden"
    And the web application should have sent no request outside its address

  Scenario: A forgotten password, reset by mail once
    Given the web application has a user "reader@example.com"
    When I ask the web application to reset the password of "reader@example.com"
    Then the web application should have mailed "reader@example.com" a password reset link
    When I follow the password reset link and choose a new password
    Then the password reset link should be refused by the web application
    And the web application's session cookies should be safe for its scheme
```

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes: the step pack 7/7 (Secure cookies behind the router), the first feature 2/2, the testing hook, users, a backup restored, a stop and start (10.7 s, 22 s), the web container capped at 1 GB by `rt_memory` |
| Docker Compose (`--runtime docker`) | `http://127.0.0.1:<port>` | Yes: the pack 7/7, users, a backup restored, a stop (0.5 s) and start; web 1 GB and mail 128 MB by `rt_memory`; the app's first start in 166 s, a peak of 735 MiB (its gems compiling) |
| Podman (`--runtime podman`) | `http://127.0.0.1:<port>` | Yes: the same; a stop in 0.7 s; a peak of 692 MiB |
| Kubernetes (`--runtime kubernetes`) | `http://<node address>:<NodePort>` | Yes (kind): the same; the pod limited to 1 GiB by `rt_memory`, before and after a stop (0.1 s) and start; a peak of 663 MiB |

Each proof built 8.1.4.1 on core 1.0.60 (DDEV first on 1.0.59, then capped through `rt_memory` on 1.0.60). The suite of
the step pack ran from this machine, its console through the runtime's own exec.

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Users

`cmd-tools-add-users.sh <name> rails` makes the user `webship-viewer@example.com` through the app's console, its
password in `.webship-rails/webship-viewer-password` (0600), never shown; `cmd-tools-cancel-users.sh <name> rails`
removes it, its sessions and its file. The step pack makes the users a scenario needs, and removes them.

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `rails-builder` | agent | Builds and fixes Rails apps: the app, its settings, its database's backup and restore |
| `rails-tester` | agent | Writes and runs scenarios with the step pack |
| `rails-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, three example features |
| `/rails-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `rails-build-and-test` | prompt | Builds a Rails app and proves it |
| `rails-scenarios-for-a-project` | prompt | Writes and runs scenarios for its users, records and guards |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-rails-project.sh ci-rails --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Rails or Ruby.

## Logo

The logo is Simple Icons' Ruby on Rails icon (`icons/rubyonrails.svg` of simple-icons 16.39.0), in the colour the set
lists for it (`#D30001`); its path is unmodified. Simple Icons gives it no licence of its own and points to the Rails
trademark policy as its guidelines (rubyonrails.org/trademarks), which allows the logo "to say 'we support Ruby on
Rails'": that is its only use here. It is not covered by this package's licence.

---

Rails, Ruby on Rails, and the Rails logo are trademarks of the Rails Foundation. This project is not endorsed by or
affiliated with Rails, the trademark owner, or the Rails Foundation.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
