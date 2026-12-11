#!/usr/bin/env bash

# Ruby on Rails for the Webship Workspace: build a Rails app of the framework's own parts (rails new, a scaffold of
# notes, the authentication generator, and a few additions of ours) on the official Ruby image, and wire the step pack
# for Rails apps into the testing setup of such a project.
#
# Placed by `plugins.sh --install rails` in core/scripts/plugins/rails/functions/, where bootstrap sources it after the
# core's own functions. Everything runs in containers. The app is made at its first start, in the container, by
# rails-demo-app.sh (nothing of it ships with the plugin); its gems are kept in the project (.webship-rails/gems), and
# the server runs as the project's own user, its main process, so a stop reaches it:
#   on DDEV        in DDEV's own web container (Ruby copied from the official image: both are Debian 12), started by a
#                  daemon, the project's address sent to its port 3000 by DDEV's router; the testing stack runs in the
#                  same container, so the step pack reaches the app's console there;
#   elsewhere      the runtime layer's generic stack on the official Ruby image by digest, its build tools added.
#
# Development by default (a workspace's app: its error pages; the sign-in rate limit raised to 500 for suites);
# --production precompiles its assets, runs its jobs in the server (Solid Queue in Puma) and keeps the framework's own
# rate limit of 10. Its secret_key_base is made into a file only its user can read, never on a command line.
#
# The project's folder: site/ (the app), .webship-rails/ (0700): env.sh (0600: the app's settings), secret_key_base
# (0600), line, the start, console and app scripts, gems/.
#
# Its database (SQLite) is the plugin's to back up and restore (the core's database hook, webship/workspace#937), through
# the app's own console and SQLite's backup API: rails_export_db copies the live database into a file; rails_import_db
# checks the file first (an SQLite database of this app, not newer than its migrations), then copies it into the live
# database the same way.
#
# A project of this builder is recognised by its mark (.ddev/config.rails.yaml on DDEV, `platform: rails` in
# compose.yaml elsewhere), and these names are the ones the core's tools look for:
#   set_rails_users          none by default
#   add_rails_users          the user "webship-viewer@example.com", its password in .webship-rails/ (cmd-tools-add-users.sh <project> rails)
#   cancel_rails_users       that user removed
#   testing_configure_rails  the step pack in the testing stack                      (cmd-tools-testing.sh <project>)
#   rails_is_project, rails_export_db, rails_import_db, rails_db_extension
#                            the database hook                                       (the row's Backup and Restore)

readonly RAILS_STEPS_PACKAGE='@webship-js/rails-steps';
readonly RAILS_STEPS_VERSION='^2.0.0';

# The lines the builder is proven with, and the Ruby they run on: the official image, by digest.
readonly RAILS_LINES='8.1.4.1 8.0.5.2';
readonly RAILS_DEFAULT_LINE='8.1.4.1';
readonly RAILS_RUBY_IMAGE='docker.io/library/ruby@sha256:5ac6b9f959a3356af5fc4f6a80a30106d99fd51785633f8a365be73cbe84e199';   # 4.0.10-slim-bookworm

readonly RAILS_PORT='3000';
readonly RAILS_OWN='.webship-rails';
readonly RAILS_SITE='site';
readonly RAILS_VIEWER='webship-viewer@example.com';
readonly RAILS_DB_EXTENSION='.sqlite3';
readonly RAILS_RUNTIMES='ddev docker podman kubernetes';
# The app's container is capped at this on every runtime, through the core's runtime layer (rt_memory, core 1.0.60):
# DDEV's web container, where the app runs on DDEV, and the stack's web container elsewhere; a person's `memory:` in
# core/config/plugin.rails.settings.yml wins. 1 GB: the app's first start compiles its gems' C extensions.
readonly RAILS_MEMORY='1g';
readonly RAILS_MAIL_MEMORY='128m';
readonly RAILS_IN_CONTAINER='/var/www/html';
# What the gems need to build (their C extensions), on the Ruby image and on DDEV's web image.
readonly RAILS_BUILD_PACKAGES='build-essential git libyaml-dev pkg-config';

# No default users.
function set_rails_users() {
  users=();
}

function rails_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function rails_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function rails_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.rails.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" rails ;
}

function rails_line_known() {
  case " ${RAILS_LINES} " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

function rails_plugin_dir() {
  echo "${WORKSPACE_SCRIPTS}/plugins/rails" ;
}

# The command the server's container runs, from the project's root in it: the plugin's start script.
function rails_serve_line() {
  echo "exec bash ./${RAILS_OWN}/rails-start.sh" ;
}

# The app's settings, read by its start script and its console: its line and environment, its address (its mail's
# links, the hosts it answers), its mail catcher, its secret's file, its gems in the project, the sign-in rate limit.
#   rails_write_env <project folder> <line> <env> <host[:port]> <protocol> <smtp host>
function rails_write_env() {
  local project_path="$1" line="$2" env="$3" host="$4" protocol="$5" smtp="$6" own ;
  own="${project_path}/${RAILS_OWN}" ;
  ( umask 077
    {
      echo "# The Rails app's settings, written by the Rails builder of the workspace; build again rather than editing by hand."
      echo "RAILS_LINE=${line}"
      echo "RAILS_ENV=${env}"
      echo "APP_HOST=${host}"
      echo "APP_PROTOCOL=${protocol}"
      echo "SMTP_HOST=${smtp}"
      echo "SMTP_PORT=1025"
      echo "SECRET_KEY_BASE_FILE=${RAILS_IN_CONTAINER}/${RAILS_OWN}/secret_key_base"
      # Development: a suite signs in more often than a person. Production keeps the framework's 10.
      [ "${env}" = development ] && echo "SIGN_IN_RATE_LIMIT=500"
      echo "GEM_HOME=${RAILS_IN_CONTAINER}/${RAILS_OWN}/gems"
      echo "BUNDLE_PATH=${RAILS_IN_CONTAINER}/${RAILS_OWN}/gems"
      echo "BUNDLE_APP_CONFIG=${RAILS_IN_CONTAINER}/${RAILS_OWN}/bundle"
      echo "HOME=${RAILS_IN_CONTAINER}/${RAILS_OWN}/home"
      # The gems' C extensions compiled one at a time: at the app's first start several compilers beside Bundler's
      # Ruby went over a 512 MB container.
      echo "BUNDLE_JOBS=1"
      echo "MAKEFLAGS=-j1"
      echo "PATH=${RAILS_IN_CONTAINER}/${RAILS_OWN}/gems/bin:/usr/local/bin:\${PATH}"
    } > "${own}/env.sh"
  ) ;
}

# The builder's own files: the secret (made once, kept on later builds), the line, the scripts.
function rails_write_own() {
  local project_path="$1" line="$2" own from ;
  own="${project_path}/${RAILS_OWN}" ; from="$(rails_plugin_dir)" ;
  mkdir -p -m 700 "${own}" && chmod 700 "${own}" || return 1 ;
  ( umask 077
    [ -s "${own}/secret_key_base" ] || python3 -c 'import secrets; print(secrets.token_hex(64), end="")' > "${own}/secret_key_base" ;
    printf '%s\n' "${line}" > "${own}/line" ;
  ) || return 1 ;
  cp "${from}/rails-start.sh" "${from}/rails-console.sh" "${from}/rails-demo-app.sh" "${own}/" || return 1 ;
}

function rails_write_ddev_config() {
  local project_path="$1" ;
  mkdir -p "${project_path}/.ddev/web-build" || return 1 ;
  # Ruby from the official image, into DDEV's web image (both Debian 12): its programs, its library and its headers,
  # not the rest of /usr/local, where DDEV keeps its own Node.js.
  {
    echo "# Ruby for the Rails app of this project, from the official image by its digest. Written by the Rails builder of"
    echo "# the workspace; build again rather than editing by hand."
    echo "COPY --from=${RAILS_RUBY_IMAGE} /usr/local/bin/ /usr/local/bin/"
    echo "COPY --from=${RAILS_RUBY_IMAGE} /usr/local/lib/libruby.so.4.0.10 /usr/local/lib/libruby.so.4.0.10"
    echo "COPY --from=${RAILS_RUBY_IMAGE} /usr/local/lib/ruby/ /usr/local/lib/ruby/"
    echo "COPY --from=${RAILS_RUBY_IMAGE} /usr/local/include/ruby-4.0.0/ /usr/local/include/ruby-4.0.0/"
    echo "RUN ln -sf libruby.so.4.0.10 /usr/local/lib/libruby.so.4.0 && ln -sf libruby.so.4.0 /usr/local/lib/libruby.so && ldconfig"
    # The build tools from Debian's own archive only: DDEV's v1.24.7 web image also lists other archives, and PHP's
    # (packages.sury.org) answers "is not signed" there, which fails apt-get update. Those lists are set aside for this
    # one apt-get only, and a trap always puts them back, even when it fails; signatures are checked as ever.
    echo "RUN mkdir -p /tmp/webship-apt \\"
    echo "  && trap 'mv /tmp/webship-apt/* /etc/apt/sources.list.d/ 2> /dev/null ; rm -rf /tmp/webship-apt /var/lib/apt/lists/*' EXIT \\"
    echo "  && find /etc/apt/sources.list.d -type f ! -name debian.sources -exec mv {} /tmp/webship-apt/ ';' \\"
    echo "  && apt-get update && apt-get install -y --no-install-recommends ${RAILS_BUILD_PACKAGES}"
  } > "${project_path}/.ddev/web-build/Dockerfile.rails" ;
  {
    echo "# The Rails app in this project: Ruby in DDEV's web container (web-build/Dockerfile.rails), the app in ../${RAILS_SITE}/,"
    echo "# started by its daemon, DDEV's router sending the project's address to its port ${RAILS_PORT}. Written by the Rails"
    echo "# builder of the workspace; build again rather than editing by hand."
    echo "web_extra_daemons:"
    echo "  - name: rails"
    echo "    command: bash ${RAILS_IN_CONTAINER}/${RAILS_OWN}/rails-start.sh"
    echo "    directory: ${RAILS_IN_CONTAINER}"
    echo "web_extra_exposed_ports:"
    echo "  - name: rails"
    echo "    container_port: ${RAILS_PORT}"
    echo "    http_port: 80"
    echo "    https_port: 443"
  } > "${project_path}/.ddev/config.rails.yaml" ;
}

function rails_runtime_config() {
  rt_claim rails || return 1 ;
  rt_stack image "${RAILS_RUBY_IMAGE}" || return 1 ;
  printf '%s\n' '# What the gems need to build (their C extensions).' \
    "RUN apt-get update && apt-get install -y --no-install-recommends ${RAILS_BUILD_PACKAGES} && rm -rf /var/lib/apt/lists/*" \
    | rt_web_build rails || return 1 ;
  rt_serve "${RAILS_PORT}" "$(rails_serve_line)" ;
}

# The memory limits of the app's containers (rt_memory, webship/workspace#1044): its web container on every runtime,
# and the stack's mail catcher off DDEV (on DDEV it runs in the web container).
function rails_memory() {
  rt_memory web "${RAILS_MEMORY}" || return 1 ;
  [ "${1:-ddev}" = ddev ] || rt_memory mail "${RAILS_MAIL_MEMORY}" ;
}

# Ruby run in the app, from this machine: the code read on the input, through the runtime's own exec (ddev exec, or the
# runtime layer's), so no secret is ever on a command line.   rails_ruby <project folder> < code
function rails_ruby() {
  local project_path="$1" ;
  # (A runtime's exec may colour its output, on either stream, or end its lines with a carriage return: Podman's compose
  # does. Both streams, those taken off, so what the app printed reads as it was.)
  ( cd "${project_path}" && ddev exec bash "${RAILS_IN_CONTAINER}/${RAILS_OWN}/rails-console.sh" ) 2>&1 | sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g; s/\r$//' ;
  return "${PIPESTATUS[0]}" ;
}

# The app answers its health check (/up), from this machine.
function rails_healthy() {
  local project_path="$1" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" rails_url)" ;
  [ "$(curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "${url}/up")" = 200 ] ;
}

# Wait for the app to answer, up to 20 minutes (its first start makes the app and installs its gems).
function rails_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 240) ; do
    rails_healthy "${project_path}" && return 0 ;
    sleep 5 ;
  done
  echo "The Rails app does not answer its health check (/up)." ;
  return 1 ;
}

function rails_build() {
  trim_project_name ;
  local base_url runtime line="${LINE:-${RAILS_DEFAULT_LINE}}" env=development host protocol smtp ;
  [ "${PRODUCTION:-no}" = yes ] && env=production ;
  runtime="$(rails_runtime)" ;
  if ! rails_line_known "${line}" ; then
    echo "Rails ${line} is not a line this builder is proven with: ${RAILS_LINES}. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${RAILS_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Rails builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F export_project_db > /dev/null || ! declare -F rt_memory > /dev/null ; then
    echo "The app's database goes through the core's database hook (webship/workspace#937) and its container is capped through the core's runtime layer (webship/workspace#1044): it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --omit-containers=db --auto < /dev/null || exit 1 ;
  rails_write_own "${project_path}" "${line}" || { echo "The Rails app's own files could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    rails_write_ddev_config "${project_path}" || exit 1 ;
    # DDEV's web container runs the app and its own mail catcher (Mailpit, SMTP on 1025).
    host="${PROJECT_NAME}.ddev.site" ; protocol=https ; smtp=127.0.0.1 ;
  else
    rails_runtime_config || { echo "The Rails app's stack could not be written through the runtime layer." ; exit 1 ; } ;
    base_url="$(rails_url)" ; host="${base_url#*://}" ; protocol="${base_url%%://*}" ; smtp=mail ;
  fi
  rails_write_env "${project_path}" "${line}" "${env}" "${host}" "${protocol}" "${smtp}" || { echo "The Rails app's settings could not be written." ; exit 1 ; } ;
  rails_memory "${runtime}" || { echo "The Rails app's memory limit could not be written through the runtime layer." ; exit 1 ; } ;
  base_url="$(rails_url)" ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Rails ${line} on Ruby 4.0.10 (${env})${runtime:+ on ${runtime}}; its first start makes the app and installs its gems (some minutes)." ;
    ddev_up start -y < /dev/null || exit 1 ;
    rails_wait "${project_path}" || exit 1 ;
    echo "${doc_name} ${PROJECT_NAME} is served: Rails ${line}, ${env}." ;
    echo "Go to ${base_url}   (add a user with cmd-tools-add-users.sh ${PROJECT_NAME} rails; its mail at $(cd "${project_path}" && rt_mail_url 2> /dev/null || echo "https://${PROJECT_NAME}.ddev.site:8026"))" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Rails ${line}, ${env}, at ${base_url} once started (its first start makes the app)." ;
    if [ "${runtime}" = 'ddev' ] ; then echo "Serve it with: cd ${PROJECT_NAME} && ddev start   (or build with --install)" ;
    else echo "Serve it with Start in its row of the dashboard (or build with --install)" ; fi
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function add_rails_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" own ;
  own="${project_path}/${RAILS_OWN}" ;
  ( umask 077 ; python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(15), end="")' > "${own}/webship-viewer-password" ) || return 1 ;
  printf '%s\n' \
    "pw = File.read(\"${RAILS_IN_CONTAINER}/${RAILS_OWN}/webship-viewer-password\").strip" \
    "u = User.find_or_initialize_by(email_address: \"${RAILS_VIEWER}\")" \
    'u.password = pw' \
    'u.save!' \
    'puts "made"' | rails_ruby "${project_path}" | grep -q '^made$' || { echo "  The user ${RAILS_VIEWER} could not be made." ; return 1 ; } ;
  echo "  The user ${RAILS_VIEWER} is made; its password is in ${RAILS_OWN}/webship-viewer-password." ;
}

function cancel_rails_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  printf '%s\n' "User.where(email_address: \"${RAILS_VIEWER}\").each { |u| u.sessions.destroy_all; u.destroy }" 'puts "removed"' \
    | rails_ruby "${project_path}" | grep -q '^removed$' || { echo "  The user ${RAILS_VIEWER} could not be removed." ; return 1 ; } ;
  rm -f "${project_path}/${RAILS_OWN}/webship-viewer-password" ;
  echo "  The user ${RAILS_VIEWER} is removed." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The database hook (webship/workspace#937): the row's Backup and Restore ask these first, on every runtime.
# ---------------------------------------------------------------------------------------------------------------------

function rails_db_extension() {
  echo "${RAILS_DB_EXTENSION}" ;
}

# Write the app's database to <file>: SQLite's own backup of the live database, through the app's console.
function rails_export_db() {
  local file="$1" project_path project out ; project_path="$(pwd)" ; project="$(basename "${project_path}")" ;
  out="$(printf '%s\n' \
    'path = Rails.root.join("tmp", "webship-backup.sqlite3").to_s' \
    'File.delete(path) if File.exist?(path)' \
    'dst = SQLite3::Database.new(path)' \
    'b = SQLite3::Backup.new(dst, "main", ActiveRecord::Base.connection.raw_connection, "main")' \
    'b.step(-1) ; b.finish ; dst.close' \
    'puts "backed up #{ActiveRecord::Base.connection_db_config.database}"' | rails_ruby "${project_path}" 2>&1)" ;
  if ! grep -q '^backed up ' <<< "${out}" || [ ! -s "${RAILS_SITE}/tmp/webship-backup.sqlite3" ] ; then
    echo "The Rails app of ${project} did not back its database up: $(tail -1 <<< "${out}" | cut -c1-200)" >&2 ;
    return 1 ;
  fi
  mv "${RAILS_SITE}/tmp/webship-backup.sqlite3" "${file}" || return 1 ;
  echo "The database of ${project} (Rails $(cat "${RAILS_OWN}/line" 2> /dev/null), $(grep -o 'storage/[^ ]*' <<< "${out}" | head -1)) is in ${file}." ;
}

# What a file holds, for the restore: "ok <its newest migration>" for an SQLite database of an app like this one (a
# users table and the framework's schema_migrations), or a reason.
function rails_db_check() {
  python3 - "$1" <<'PYEOF'
import sqlite3, sys
path = sys.argv[1]
try:
    with open(path, 'rb') as f:
        if f.read(16) != b'SQLite format 3\x00':
            print('not an SQLite database'); sys.exit(0)
    db = sqlite3.connect(f'file:{path}?mode=ro', uri=True)
    tables = {r[0] for r in db.execute("select name from sqlite_master where type = 'table'")}
    if 'schema_migrations' not in tables or 'users' not in tables:
        print('an SQLite database, but not of a Rails app with users'); sys.exit(0)
    print('ok', max((r[0] for r in db.execute('select version from schema_migrations')), default='0'))
except Exception as e:
    print(f'not readable ({e})')
PYEOF
}

# Put <file> back as the app's database: an SQLite database of an app like this one, not newer than its migrations;
# copied into the live database with SQLite's backup API, through the app's console, then checked.
function rails_import_db() {
  local file="$1" project_path project check newest made out ; project_path="$(pwd)" ; project="$(basename "${project_path}")" ;
  check="$(rails_db_check "${file}")" ;
  if [ "${check%% *}" != ok ] ; then
    echo "${file##*/} is ${check}. Nothing was changed." >&2 ;
    return 1 ;
  fi
  made="${check#ok }" ;
  newest="$(ls "${RAILS_SITE}/db/migrate" 2> /dev/null | sed -n 's/^\([0-9]\{14\}\)_.*/\1/p' | sort | tail -1)" ;
  if [ -n "${newest}" ] && [ "${made}" \> "${newest}" ] ; then
    echo "${file##*/} was made by a newer app (its migrations reach ${made}, this app's ${newest}). Nothing was changed." >&2 ;
    return 1 ;
  fi
  cp "${file}" "${RAILS_SITE}/tmp/webship-restore.sqlite3" || return 1 ;
  out="$(printf '%s\n' \
    'path = Rails.root.join("tmp", "webship-restore.sqlite3").to_s' \
    'src = SQLite3::Database.new(path, readonly: true)' \
    'b = SQLite3::Backup.new(ActiveRecord::Base.connection.raw_connection, "main", src, "main")' \
    'b.step(-1) ; b.finish ; src.close ; File.delete(path)' \
    'ActiveRecord::Base.connection.reconnect!' \
    'puts "restored #{User.count} users"' | rails_ruby "${project_path}" 2>&1)" ;
  rm -f "${RAILS_SITE}/tmp/webship-restore.sqlite3" ;
  if ! grep -q '^restored ' <<< "${out}" ; then
    echo "The Rails app of ${project} did not take ${file##*/}: $(tail -1 <<< "${out}" | cut -c1-200)" >&2 ;
    return 1 ;
  fi
  echo "The database of ${project} is now ${file##*/} ($(grep '^restored ' <<< "${out}" | sed 's/^restored //'))." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The app's console for the step pack, as the words of a command, per runtime: on DDEV the suite runs in the web
# container, where the app is; elsewhere from this machine, through the runtime's own exec. With a core that has the
# commands of an app (webship/workspace#1056, core 1.0.70), the console is one of them, and the same words reach it on
# every runtime, from the core's tests container too; the Ruby and any password travel on its input, never as words.
function rails_console_words() {
  local project_path="$1" runtime="$2" name ; name="$(basename "${project_path}")" ;
  local script="${RAILS_IN_CONTAINER}/${RAILS_OWN}/rails-console.sh" ;
  if declare -F rt_test_command > /dev/null && [ -f "${project_path}/.webship/test-commands/console.sh" ] ; then
    printf '["node", ".webship/runtime/app-command.js", "console"]' ; return 0 ;
  fi
  case "${runtime}" in
    ddev) printf '["bash", "%s"]' "${script}" ;;
    docker|podman) printf '["%s", "exec", "-i", "-u", "www-data", "%s-web-1", "bash", "%s"]' "${runtime}" "${name}" "${script}" ;;
    kubernetes) printf '["kubectl", "--context", "%s", "-n", "ws-%s", "exec", "-i", "deploy/web", "-c", "web", "--", "runuser", "-u", "www-data", "--", "bash", "%s"]' "${WORKSPACE_KUBE_CONTEXT:-kind-webship}" "${name}" "${script}" ;;
  esac
}

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, and its settings:
# the app's console, its mail catcher, and its secret_key_base read at the run from the project's own file (only to keep
# it out of the output; never written into cucumber.js). Every part is skipped when it is already done.
function testing_configure_rails() {
  local project_path="$1" address runtime console mail ;
  rails_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Rails: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" rails_url)" ;
  runtime="$(cd "${project_path}" && rails_runtime)" ;
  # The app's console as a command of the app (webship/workspace#1056), where the core has them.
  if declare -F rt_test_command > /dev/null ; then
    printf 'exec bash %s/%s/rails-console.sh\n' "${RAILS_IN_CONTAINER}" "${RAILS_OWN}" | rt_test_command console "${project_path}" || return 1 ;
  fi
  console="$(rails_console_words "${project_path}" "${runtime}")" ;
  if [ "${runtime}" = ddev ] ; then mail="http://127.0.0.1:8025" ; else mail="$(cd "${project_path}" && rt_mail_url 2> /dev/null)" ; fi
  echo "Adding the step pack for Rails apps (${RAILS_STEPS_PACKAGE} ${RAILS_STEPS_VERSION}).";
  python3 - "${project_path}" "${RAILS_STEPS_PACKAGE}" "${RAILS_STEPS_VERSION}" "${address}" "${RAILS_OWN}" "${console}" "${mail}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own, console, mail = sys.argv[1:8]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*webApp:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// The Rails app: its console (the Ruby on its input run in the app), its mail catcher, its secret_key_base read at",
             "// the run from the project's own file, only to keep it out of the output (never written here).",
             "webApp: {",
             "  console: process.env.WEB_APP_CONSOLE ? JSON.parse(process.env.WEB_APP_CONSOLE) : %s," % console,
             "  mailUrl: process.env.WEB_APP_MAIL_URL || %s," % json.dumps(mail),
             "  secretKeyBase: (() => { try { return require('fs').readFileSync(require('path').join(__dirname, '%s/secret_key_base'), 'utf8').trim(); } catch (e) { return ''; } })()," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print("  cucumber.js: the app's console, its mail catcher, its secret_key_base read at the run")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the app (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="$(rails_plugin_dir)/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
