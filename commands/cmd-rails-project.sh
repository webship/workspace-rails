#!/usr/bin/env bash

# workspace-name: Ruby on Rails (web framework)

# Installed by the Rails plugin (plugins.sh --install rails); __WORKSPACE__ is the workspace it was installed into.
#
# Make a Rails app of the framework's own parts (rails new, a scaffold of notes, the authentication generator, a few
# additions) at its first start, on the official Ruby image (Rails 8.1.4.1, the latest, or 8.0.5.2 with --line; both on
# Ruby 4.0.10). Development by default; --production precompiles its assets and keeps the framework's sign-in rate
# limit. Its secret_key_base is made here (.webship-rails/secret_key_base, 0600). The workspace is container-based (DDEV
# by default, at https://<name>.ddev.site); --runtime docker, podman or kubernetes builds it on Docker Compose, Podman or
# a Kubernetes cluster instead.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="rails";
distribution_title="Rails";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/rails/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/rails/args/arg-rails.sh || exit 1 ;

shift $#;

rails_build ;
