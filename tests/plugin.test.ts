import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the plugin, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
  assert.match(manifest.featuresSite, /^cmd-rails-project\.sh ci-rails --install --runtime docker$/, 'CI builds the app on Docker Compose for the features');
});

test('the builder finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/rails\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-rails.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-rails-project.sh'), /^# workspace-name: Ruby on Rails \(web framework\)$/m, 'the builder carries the name the Build list shows');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('the functions carry the names the core\'s tools look for, and run the official Ruby image by digest', () => {
  const src = read('scripts/functions/fun-rails.sh');
  for (const fn of ['set_rails_users', 'add_rails_users', 'cancel_rails_users', 'testing_configure_rails', 'rails_build',
    'rails_is_project', 'rails_export_db', 'rails_import_db', 'rails_db_extension']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  assert.match(src, /--project-type=generic --webserver-type=generic --docroot=""/, 'the app\'s own server serves the app');
  assert.match(src, /--omit-containers=db/, 'DDEV\'s db is omitted: the app keeps its own SQLite');
  assert.match(src, /^readonly RAILS_RUBY_IMAGE='docker\.io\/library\/ruby@sha256:5ac6b9f959a3356af5fc4f6a80a30106d99fd51785633f8a365be73cbe84e199';/m, 'Ruby 4.0.10 pinned by digest');
  assert.match(src, /^readonly RAILS_LINES='8\.1\.4\.1 8\.0\.5\.2';$/m, 'the two lines');
  assert.doesNotMatch(src, /:latest\b|@latest\b/, 'nothing is taken at latest');
  assert.match(src, /^readonly RAILS_STEPS_VERSION='\^2\.0\.\d+';$/m, 'the testing setup takes the pack\'s release line');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
  // DDEV: Ruby from the official image into DDEV's web image, its own programs only (DDEV keeps Node.js in /usr/local).
  assert.match(src, /COPY --from=\$\{RAILS_RUBY_IMAGE\} \/usr\/local\/lib\/ruby\/ \/usr\/local\/lib\/ruby\//);
  assert.doesNotMatch(src, /COPY --from=\$\{RAILS_RUBY_IMAGE\} \/usr\/local\/ \/usr\/local\//, 'not the whole of /usr/local');
  assert.match(src, /web_extra_daemons:/);
  assert.match(src, /container_port: \$\{RAILS_PORT\}/);
  // Production keeps the framework's rate limit: 500 only in development.
  assert.match(src, /\[ "\$\{env\}" = development \] && echo "SIGN_IN_RATE_LIMIT=500"/);
  for (const line of src.split('\n')) {
    if (/^\s*(python3? -m pip|pip|gem|bundle|rails|bin\/rails|ruby) /.test(line)) assert.fail(`a tool of the app runs on the host: ${line.trim()}`);
  }
});

test('the start script: the app made once, its gems in the project, production precompiled, the server as the main process', () => {
  const start = read('scripts/rails-start.sh');
  assert.match(start, /^set -a ; \. \.\/\.webship-rails\/env\.sh ; set \+a$/m, 'the app\'s settings');
  assert.match(start, /\[ ! -f site\/config\/application\.rb \]/, 'made once');
  assert.match(start, /bin\/rails assets:precompile/, 'production precompiles');
  assert.match(start, /SOLID_QUEUE_IN_PUMA=1/, 'and runs its jobs in the server');
  assert.match(start, /^exec bin\/rails server -b 0\.0\.0\.0 -p 3000$/m, 'the server as the main process, so a stop reaches it');
  const console_ = read('scripts/rails-console.sh');
  assert.match(console_, /^exec bin\/rails runner -$/m, 'the console reads Ruby on its input');
  const app = read('scripts/rails-demo-app.sh');
  assert.strictEqual(app, fs.existsSync(path.join(PKG, '..', 'rails-steps', 'demo', 'rails-demo-app.sh')) ? fs.readFileSync(path.join(PKG, '..', 'rails-steps', 'demo', 'rails-demo-app.sh'), 'utf8') : app, 'the same app as the step pack\'s demo');
  assert.match(app, /SecureCookiesOnHttps/, 'Secure on https only');
  assert.match(app, /config\.force_ssl = false/, 'never force_ssl');
  assert.doesNotMatch(app, /https?:\/\/(?!localhost)[a-z]/, 'nothing is fetched from a site but the gems\' own');
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'rails', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant is told about ${c}`);
  for (const a of AGENTS) assert.ok(calls[0].includes(a), `the assistant is told about ${a}`);
  assert.ok(calls[0].includes('cmd-tools-testing.sh <name>'), 'and how an app gets the step pack');
  assert.ok(calls[0].includes('1056'), 'and where a suite runs off DDEV');
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const docs = ['README.md', ...manifest.ai.agents, 'scripts/functions/fun-rails.sh'];
  for (const f of docs) {
    const src = read(f);
    assert.doesNotMatch(src, /DDEV-only/i, `${f}: the workspace is container-based, DDEV by default`);
    assert.doesNotMatch(src, /\/home\/(?!YOUR_USER)[a-z]/, `${f} carries no personal path`);
    const mails = src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || [];
    for (const m of mails) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
  for (const c of COMMANDS) assert.ok(read('README.md').includes(c), `the README lists ${c}`);
});
