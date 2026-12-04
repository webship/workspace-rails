/**
 * Ruby on Rails for Webship Workspace: a plugin for apps of the Rails framework.
 *
 * What the package carries is placed by the installer from the manifest: the builder in the sites folders, its
 * functions, argparse and machine files (the app's start and console scripts, the script that makes the app, a first
 * feature) under core/scripts/plugins/rails/, and its AI items (ai/) in the AI folders. The builder makes a Rails app at
 * its first start on the official Ruby image by digest; its SQLite database is the plugin's to back up and restore (the
 * core's database hook). The step pack (@webship-js/rails-steps) goes into the testing setup of such a project with the
 * core's `cmd-tools-testing.sh <project>`. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, which its functions are named after. */
export const PLATFORM = 'rails';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-rails-project.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['rails-builder', 'rails-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['rails-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['rails-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['rails-build-and-test', 'rails-scenarios-for-a-project'];

/** What the assistant is told about Rails in this workspace. */
export function assistantContext(): string {
  return [
    'Ruby on Rails (a plugin, @webship.co/workspace-rails): its builder makes a Rails app of the framework\'s own parts (rails new, a scaffold',
    'of notes, the authentication generator, a few additions) at its first start on the official Ruby image by digest, with',
    '`bash cmd-rails-project.sh <name> --install` from a sites folder (dev, test, sandboxes, demos), at https://<name>.ddev.site: Rails 8.1.4.1',
    'by default, or `--line 8.0.5.2`, both on Ruby 4.0.10; development by default (the sign-in rate limit raised to 500 for suites),',
    '`--production` precompiles its assets and keeps the framework\'s rate limit of 10. On DDEV it runs in DDEV\'s web container; its app is in',
    '<project>/site/, its secret_key_base in <project>/.webship-rails/secret_key_base. The row\'s Backup and Restore use SQLite\'s own backup',
    'API through the app\'s console (the core\'s database hook). `--runtime docker`, `podman` or `kubernetes` builds it there instead.',
    '`bash cmd-tools-add-users.sh <name> rails` makes the user webship-viewer@example.com (its password in .webship-rails/).',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the step pack @webship-js/rails-steps: its steps make users through the',
    'app\'s console, sign in and out, make, edit and destroy a scaffold\'s records, reset a password by mail, check the cookies, CSRF and',
    'health, and remove what a scenario made. Off DDEV run such a suite from the host (the core\'s tests container cannot reach the app\'s',
    'console yet, webship/workspace#1056).',
    `For building or fixing a Rails project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never print or paste a password, a session cookie, the secret_key_base or a reset token.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
