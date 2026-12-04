Build a Ruby on Rails app in a sites folder, serve it, and prove it with webship-js.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Build the Rails app named <name> in this sites folder, serve it and test it with webship-js
# ~/workspace/<dev|test|sandboxes|demos> · https://<name>.ddev.site · container-based (DDEV by default)
# the builder deletes a project of the same name first: stop if <name> is a project somebody still needs
# nothing on the host: never print a password, a session cookie, the secret_key_base or a reset token
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-rails-project.sh <name> --install   (the app, made at its first start: some minutes)
2. bash cmd-tools-testing.sh <name>   (webship-js, the step pack for Rails apps, the app's console and mail catcher, a first feature)
3. bash cmd-tools-testing.sh <name> --run, and read every failure from its message and hint
4. Add one scenario of your own for <what a person does with notes>, from the skill rails-scenarios, and run it

Report the address, what ran, what passed, and what you changed.
"""
```
