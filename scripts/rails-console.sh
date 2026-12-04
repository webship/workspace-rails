#!/usr/bin/env bash
# The Rails app's console: the Ruby read on its input, run in the app (bin/rails runner -), with the app's settings. What
# the builder's tools and the step pack run in the app goes through here, its secrets on the input, never on a command
# line. Placed by the Rails builder of the workspace.
set -e
cd /var/www/html
set -a ; . ./.webship-rails/env.sh ; set +a
cd site
exec bin/rails runner -
