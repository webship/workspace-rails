#!/usr/bin/env bash
# The Rails app's start in its container, from the project's folder (/var/www/html), as the project's own user: its
# settings (.webship-rails/env.sh); the app made once by rails-demo-app.sh (rails new, a scaffold, the authentication
# generator, the plugin's additions; its gems in .webship-rails/gems); in production its assets precompiled once and its
# jobs run in the server; its database prepared; then the server itself as the main process, so a stop reaches it.
# Placed by the Rails builder of the workspace.
set -e
cd /var/www/html
set -a ; . ./.webship-rails/env.sh ; set +a
mkdir -p "${GEM_HOME}" "${BUNDLE_APP_CONFIG}" "${HOME}"
# Made in a folder of its own and moved into place only once whole: a make cut short (a network that drops) leaves no
# half app for the next start to trust; the next start makes it again from nothing.
if [ ! -f site/config/application.rb ] ; then
  rm -rf site site.new
  mkdir site.new
  ( cd site.new && bash ../.webship-rails/rails-demo-app.sh "${RAILS_LINE}" notes )
  mv site.new/notes site && rmdir site.new
fi
cd site
if [ "${RAILS_ENV}" = production ] ; then
  [ -f public/assets/.manifest.json ] || bin/rails assets:precompile
  export SOLID_QUEUE_IN_PUMA=1
fi
bin/rails db:prepare
exec bin/rails server -b 0.0.0.0 -p 3000
