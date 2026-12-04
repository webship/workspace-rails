Write webship-js scenarios for a Ruby on Rails app of the workspace: users, signing in, a scaffold's records, a password reset, and the app's guards.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write webship-js scenarios for the Rails app <name> in this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · container-based (DDEV by default) · nothing on the host
# the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-tools-testing.sh <name>   (when it has no cucumber.js yet)
2. Read the skill rails-scenarios for the phrases, and the app's scaffolds (site/app/models)
3. Write tests/features/<subject>.feature: what a person makes, changes and is refused, and that nothing is asked of another site
4. bash cmd-tools-testing.sh <name> --run --path tests/features/<subject>.feature, until it passes twice

Report the scenarios, what they check, and what passed.
"""
```
