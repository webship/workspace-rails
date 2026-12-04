---
name: rails-scenarios
description: The phrases of the step pack for Rails apps (@webship-js/rails-steps) for webship-js scenarios of a Ruby on Rails app built in the container-based Webship Workspace (DDEV by default) with cmd-rails-project.sh — users made through the app's console, signing in and out, a scaffold's records made, edited, destroyed with Turbo's confirm and refused with their errors, notices, the cookies' flags, the CSRF refusal and health check, a password reset by mail, the development error page. Use when writing or fixing a feature for such a project, or when a step about the web application does not match.
---

# Scenarios for a Ruby on Rails app

A person signs in to the app (the authentication generator's pages), keeps records of a scaffold (the builder's app
has notes: a title and a body), and resets a forgotten password by mail. The pack's phrases say "the web application",
never the platform's name. The workspace is container-based (DDEV by default). The pack's own features are its
examples: `examples/session.feature` (signing in and out, a password reset), `examples/notes.feature` (a note made,
edited, destroyed, refused) and `examples/app.feature` (the health check, CSRF, the development error page).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Rails.** Start with `ch10-authentication-authorization.md` (signing in, sessions, password resets),
  `ch11-api-testing-recipes.md` (the app's answers and refusals: CSRF, 422) and `ch44-javascript-and-friendly-errors.md` (the
  browser's own errors, allowed only at their moments).
## Keeping a suite green

- The builder's app has three made-up notes as seeds: "The harbour walk", "The lighthouse steps", "The market list".
- A user a scenario needs is made with `Given the web application has a user "<email>"`: a random password in memory,
  made through the app's console (on DDEV in its web container; elsewhere the suite runs from this machine), removed
  with its sessions at the scenario's end. Records made with `When I create a "<resource>" …` are removed too.
- Forms are sent by Turbo: the steps wait on the app's answer. A refused form's 422 is allowed in its own step only.
- The reset mail is read from the mail catcher, never the log; ask for a reset only for a user the scenario made.
- Tag a scenario that needs the development error page `@development`.

## The phrases

22 step definitions; each has five examples in its JSDoc block.

### `rails-session.steps.js` (5)

- `Given the web application has a user "<email>"`
- `Given I am signed in to the web application as "<email>"`
- `When I try to sign in to the web application as "<email>" with a wrong password`
- `When I sign out of the web application`
- `Then I should be signed out of the web application`

### `rails-resources.steps.js` (8)

- `When I create a "<resource>" in the web application with:` (a table of `| label | value |`)
- `When I try to create a "<resource>" in the web application with:`
- `When I edit the "<resource>" "<text>" in the web application with:`
- `When I destroy the "<resource>" "<text>" in the web application and confirm` / `and cancel`
- `Then the web application should list the "<resource>" "<text>"` / `should not list`
- `Then the web application should say "<text>"`
- `Then the web application should show the error "<text>"`

### `rails-app.steps.js` (9)

- `Then the web application's session cookies should be safe for its scheme`
- `Then the web application should refuse a "<METHOD> <path>" without its CSRF token`
- `Then the web application's health check should answer 200`
- `When I ask the web application to reset the password of "<email>"`
- `Then the web application should have mailed "<email>" a password reset link`
- `When I follow the password reset link and choose a new password`
- `Then the password reset link should be refused by the web application`
- `Then the web application should show its error page for a missing "<resource>"` (`@development`)
- `Then the web application should have sent no request outside its address`
