import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-rails.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `rails-${name}-`));
const RUBY = 'docker.io/library/ruby@sha256:5ac6b9f959a3356af5fc4f6a80a30106d99fd51785633f8a365be73cbe84e199';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A workspace with the tooling folder the installer would have filled, and a project folder. */
function workspace(kind: 'rails' | 'drupal') {
  const root = tmp('ws');
  const dir = path.join(root, 'dev', 'rl1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: rl1\ntype: ${kind === 'drupal' ? 'drupal11' : 'generic'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.rails.yaml'), '# Rails in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'rl1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plug = path.join(scripts, 'plugins', 'rails');
  fs.mkdirSync(plug, { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/rails-start.sh', 'scripts/rails-console.sh', 'scripts/rails-demo-app.sh']) {
    fs.copyFileSync(path.join(PKG, f), path.join(plug, path.basename(f)));
  }
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

// A stand-in for the app's console: the Ruby it is given written to LOG, its answer as the app's would be.
//   FAIL  console: the app does not take it
const CONSOLE = `rails_ruby() { local code ; code="$(cat)" ; printf 'ruby:%s\\n' "$code" >> "$LOG" ; [ "\${FAIL:-}" = console ] && { echo 'boom' ; return 1 ; } ;
  case "$code" in
    *Backup.new\\(dst*) mkdir -p site/tmp && printf 'SQLite format 3\\0db' > site/tmp/webship-backup.sqlite3 ; echo 'backed up storage/development.sqlite3' ;;
    *Backup.new\\(ActiveRecord*) echo 'restored 2 users' ;;
    *destroy*) echo removed ;;
    *) echo made ;;
  esac ; } ; rails_healthy() { echo "healthy $1" >> "$LOG" ; return 0 ; } ;`;

/** An SQLite database file like a Rails app's (or not), made with Python's sqlite3. */
function database(file: string, tables: string[], version = '20261204120000') {
  const r = spawnSync('python3', ['-c', `
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
for t in sys.argv[3:]:
    db.execute(f'create table {t} (version text)' if t == 'schema_migrations' else f'create table {t} (id integer)')
if 'schema_migrations' in sys.argv[3:]:
    db.execute('insert into schema_migrations values (?)', (sys.argv[2],))
db.commit()
`, file, version, ...tables], { encoding: 'utf8' });
  assert.strictEqual(r.status, 0, r.stderr);
}

test('no default users; the user tools make and remove the viewer through the app\'s console, its password never on a command line', () => {
  const { root } = workspace('rails');
  const own = path.join(root, 'dev', 'rl1', '.webship-rails');
  fs.mkdirSync(own);
  const r = bash(`${CONSOLE} set_rails_users ; echo "users=\${#users[@]}" ; add_rails_users ; ls -l ${own}/webship-viewer-password | cut -c1-10 ; cancel_rails_users`, { WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.match(r.stdout, /^users=0$/m);
  assert.match(r.stdout, /^-rw-------$/m, 'the password file is 0600');
  assert.match(r.calls, /File\.read\("\/var\/www\/html\/\.webship-rails\/webship-viewer-password"\)/, 'the console reads the password from its file');
  assert.match(r.calls, /User\.where\(email_address: "webship-viewer@example\.com"\)\.each/);
  assert.ok(!fs.existsSync(path.join(own, 'webship-viewer-password')), 'removed with the user');
});

test('the testing hook adds the step pack, the app\'s console and mail catcher, its secret read at the run, the address and a first feature, once', () => {
  const { dir, scripts } = workspace('rails');
  fs.mkdirSync(path.join(dir, '.webship-rails'));
  fs.writeFileSync(path.join(dir, '.webship-rails', 'secret_key_base'), 'secret-of-the-test');
  const r = bash(`testing_configure_rails ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'rl1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/rails-steps'], '^2.0.0');
  assert.doesNotMatch(fs.readFileSync(path.join(dir, 'cucumber.js'), 'utf8'), /secret-of-the-test/, 'the secret is never written into cucumber.js');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { WEB_APP_CONSOLE: '', WEB_APP_MAIL_URL: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/rails-steps/tests/step-definitions/*.js'));
  assert.deepStrictEqual(config.worldParameters.webApp.console, ['bash', '/var/www/html/.webship-rails/rails-console.sh'], 'on DDEV the suite runs in the web container, with the app');
  assert.strictEqual(config.worldParameters.webApp.mailUrl, 'http://127.0.0.1:8025', 'DDEV\'s Mailpit, from inside the web container');
  assert.strictEqual(config.worldParameters.webApp.secretKeyBase, 'secret-of-the-test', 'read from the project\'s file at the run');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://rl1.ddev.site');
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_rails ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'rl1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook leaves any other project alone', () => {
  const { dir, scripts } = workspace('drupal');
  const r = bash(`testing_configure_rails ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('the app\'s console for the pack, per runtime: in the web container on DDEV, through the runtime from this machine elsewhere', () => {
  const words = (rt: string) => JSON.parse(bash(`rails_console_words /x/dev/rl1 ${rt}`).stdout);
  assert.deepStrictEqual(words('ddev'), ['bash', '/var/www/html/.webship-rails/rails-console.sh']);
  assert.deepStrictEqual(words('docker'), ['docker', 'exec', '-i', '-u', 'www-data', 'rl1-web-1', 'bash', '/var/www/html/.webship-rails/rails-console.sh']);
  assert.deepStrictEqual(words('podman').slice(0, 2), ['podman', 'exec']);
  assert.deepStrictEqual(words('kubernetes').slice(0, 6), ['kubectl', '--context', 'kind-webship', '-n', 'ws-rl1', 'exec']);
});

test('with a core that has the commands of an app (webship/workspace#1056), the console is one of them, the same words on every runtime', () => {
  const root = tmp('cmd');
  const dir = path.join(root, 'rl1');
  fs.mkdirSync(path.join(dir, '.webship', 'test-commands'), { recursive: true });
  // An older core: no rt_test_command, so the words stay the runtime's own, even with a declared console.
  fs.writeFileSync(path.join(dir, '.webship', 'test-commands', 'console.sh'), 'exec bash /var/www/html/.webship-rails/rails-console.sh\n');
  assert.deepStrictEqual(JSON.parse(bash(`rails_console_words ${dir} docker`).stdout)[0], 'docker');
  // A core that has them: the app's command, on DDEV and off it.
  const withCore = (rt: string) => JSON.parse(bash(`rt_test_command() { :; }\nrails_console_words ${dir} ${rt}`).stdout);
  for (const rt of ['docker', 'kubernetes', 'ddev']) assert.deepStrictEqual(withCore(rt), ['node', '.webship/runtime/app-command.js', 'console'], rt);
  // Not declared yet: the runtime's words.
  fs.rmSync(path.join(dir, '.webship', 'test-commands', 'console.sh'));
  assert.deepStrictEqual(JSON.parse(bash(`rt_test_command() { :; }\nrails_console_words ${dir} docker`).stdout)[0], 'docker');
});

test('a new project on DDEV: Ruby from the official image into the web container, its settings, a secret of its own (never shown), started and waited for', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${CONSOLE} rails_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl2', INSTALL: 'yes', LINE: '8.0.5.2' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'rl2');
  const own = path.join(dir, '.webship-rails');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  for (const f of ['secret_key_base', 'env.sh']) assert.strictEqual(fs.statSync(path.join(own, f)).mode & 0o777, 0o600, f);
  const secret = fs.readFileSync(path.join(own, 'secret_key_base'), 'utf8');
  assert.ok(secret.length >= 128);
  assert.ok(!r.calls.includes(secret) && !r.stdout.includes(secret), 'the secret is never on a command line or in the output');
  for (const f of ['rails-start.sh', 'rails-console.sh', 'rails-demo-app.sh']) assert.ok(fs.existsSync(path.join(own, f)), f);
  const env = fs.readFileSync(path.join(own, 'env.sh'), 'utf8');
  for (const line of ['RAILS_LINE=8.0.5.2', 'RAILS_ENV=development', 'APP_HOST=rl2.ddev.site', 'APP_PROTOCOL=https', 'SMTP_HOST=127.0.0.1', 'SIGN_IN_RATE_LIMIT=500',
    'SECRET_KEY_BASE_FILE=/var/www/html/.webship-rails/secret_key_base', 'GEM_HOME=/var/www/html/.webship-rails/gems']) {
    assert.ok(env.split('\n').includes(line), line);
  }
  const docker = fs.readFileSync(path.join(dir, '.ddev', 'web-build', 'Dockerfile.rails'), 'utf8');
  assert.ok(docker.includes(`COPY --from=${RUBY} /usr/local/lib/ruby/ /usr/local/lib/ruby/`));
  assert.match(docker, /apt-get install -y --no-install-recommends build-essential git libyaml-dev pkg-config/);
  const conf = fs.readFileSync(path.join(dir, '.ddev', 'config.rails.yaml'), 'utf8');
  assert.match(conf, /command: bash \/var\/www\/html\/\.webship-rails\/rails-start\.sh/);
  assert.match(conf, /container_port: 3000\n {4}http_port: 80\n {4}https_port: 443/);
  assert.match(r.calls, /ddev config --project-type=generic[\s\S]*ddev start -y\n[\s\S]*healthy /);
  assert.match(r.calls, /^rt_memory web 1g$/m, 'DDEV\'s web container, where the app runs, capped through the core');
  assert.doesNotMatch(r.calls, /^rt_memory mail/m, 'DDEV\'s mail catcher is in the web container');
});

test('an older Workspace, without the core\'s memory limit: said, before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash('unset -f rt_memory ; rails_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl6' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /needs Webship Workspace 1\.0\.60 or newer/);
  assert.doesNotMatch(r.calls, /ddev config/);
});

test('--production: the framework\'s rate limit kept (no 500), assets precompiled at the start', () => {
  const { root, scripts } = workspace('drupal');
  const r = bash(`${CONSOLE} rails_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl3', PRODUCTION: 'yes' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const env = fs.readFileSync(path.join(root, 'dev', 'rl3', '.webship-rails', 'env.sh'), 'utf8');
  assert.match(env, /^RAILS_ENV=production$/m);
  assert.doesNotMatch(env, /SIGN_IN_RATE_LIMIT/, 'never 500 in production');
});

test('an unproven line, a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = workspace('drupal');
  for (const env of [{ LINE: '7.2.4' }, { PROJECT_NAME: 'Bad_Name' }] as Record<string, string>[]) {
    const r = bash('rails_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl4', ...env });
    assert.strictEqual(r.status, 1, JSON.stringify(env));
    assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  }
  const r = bash('runtime_of() { echo lando ; } ; rails_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl4' });
  assert.match(r.stdout, /not proven for it yet/);
});

for (const rt of ['docker', 'podman']) {
  test(`on ${rt}: the official Ruby image as the stack with its build tools, the app's start, its mail to the stack's catcher`, () => {
    const { root, scripts } = workspace('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $1: $(grep -v '^#' | tr '\\n' ' ')" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} rails_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'rl5' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /^rt_claim rails$/m);
    assert.ok(r.calls.includes(`rt_stack image ${RUBY}\n`));
    assert.match(r.calls, /^rt_web_build rails: RUN apt-get update && apt-get install -y --no-install-recommends build-essential git libyaml-dev pkg-config/m);
    assert.match(r.calls, /^rt_serve 3000 exec bash \.\/\.webship-rails\/rails-start\.sh$/m);
    assert.match(r.calls, /^rt_memory web 1g\nrt_memory mail 128m$/m, 'the web container and the stack\'s mail catcher capped through the core');
    const env = fs.readFileSync(path.join(root, 'dev', 'rl5', '.webship-rails', 'env.sh'), 'utf8');
    assert.match(env, /^APP_HOST=127\.0\.0\.1:8600$/m);
    assert.match(env, /^APP_PROTOCOL=http$/m);
    assert.match(env, /^SMTP_HOST=mail$/m);
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
  });
}

test('Backup: SQLite\'s own backup of the live database, through the app\'s console, moved out of the app', () => {
  const dir = tmp('backup');
  fs.mkdirSync(path.join(dir, '.webship-rails'));
  fs.writeFileSync(path.join(dir, '.webship-rails', 'line'), '8.1.4.1\n');
  const r = bash(`${CONSOLE} rails_export_db backup.sqlite3`, { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /SQLite3::Backup\.new\(dst, "main", ActiveRecord::Base\.connection\.raw_connection, "main"\)/);
  assert.match(fs.readFileSync(path.join(dir, 'backup.sqlite3'), 'utf8'), /^SQLite format 3/);
  assert.ok(!fs.existsSync(path.join(dir, 'site', 'tmp', 'webship-backup.sqlite3')), 'nothing left in the app');
  assert.match(r.stdout, /storage\/development\.sqlite3/);
});

function restoreDir() {
  const dir = tmp('restore');
  fs.mkdirSync(path.join(dir, '.webship-rails'));
  fs.mkdirSync(path.join(dir, 'site', 'db', 'migrate'), { recursive: true });
  fs.mkdirSync(path.join(dir, 'site', 'tmp'), { recursive: true });
  fs.writeFileSync(path.join(dir, 'site', 'db', 'migrate', '20261204120000_create_users.rb'), '');
  return dir;
}

test('Restore refuses, before anything is changed: no SQLite database, a database of another app, one made by newer migrations', () => {
  for (const [make, said] of [
    [(f: string) => fs.writeFileSync(f, 'not a database'), /is not an SQLite database/],
    [(f: string) => database(f, ['posts']), /not of a Rails app with users/],
    [(f: string) => database(f, ['schema_migrations', 'users'], '20271231000000'), /made by a newer app \(its migrations reach 20271231000000, this app's 20261204120000\)/],
  ] as [(f: string) => void, RegExp][]) {
    const dir = restoreDir();
    make(path.join(dir, 'b.sqlite3'));
    const r = bash(`${CONSOLE} rails_import_db b.sqlite3`, { CWD: dir });
    assert.strictEqual(r.status, 1);
    assert.match(r.stderr, said);
    assert.match(r.stderr, /Nothing was changed/);
    assert.doesNotMatch(r.calls, /ruby:/, 'the app is not asked');
  }
});

test('Restore of a database of this app: copied into the live one with SQLite\'s backup API, through the console, then checked', () => {
  const dir = restoreDir();
  database(path.join(dir, 'b.sqlite3'), ['schema_migrations', 'users']);
  const r = bash(`${CONSOLE} rails_import_db b.sqlite3`, { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /SQLite3::Backup\.new\(ActiveRecord::Base\.connection\.raw_connection, "main", src, "main"\)/);
  assert.match(r.stdout, /is now b\.sqlite3 \(2 users\)/);
  assert.ok(!fs.existsSync(path.join(dir, 'site', 'tmp', 'webship-restore.sqlite3')), 'the copy is gone');
  const failed = bash(`${CONSOLE} rails_import_db b.sqlite3`, { CWD: dir, FAIL: 'console' });
  assert.strictEqual(failed.status, 1);
  assert.match(failed.stderr, /did not take b\.sqlite3/);
});

test('the console\'s answer reads as the app printed it: a runtime\'s colour codes and carriage returns taken off', () => {
  const dir = tmp('console');
  const r = bash(`ddev() { cat > /dev/null ; printf '\\033[0m' >&2 ; printf 'backed up storage/development.sqlite3\\r\\n\\033[1;32mrestored 2 users\\033[0m\\n' ; } ; echo 'puts 1' | rails_ruby ${dir}`);
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(r.stdout, 'backed up storage/development.sqlite3\nrestored 2 users\n');
});

test('the first feature names no platform in the words of a step', () => {
  const lines = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(lines.length >= 8);
  for (const s of lines) assert.doesNotMatch(s, /rails|ruby/i, s);
});
