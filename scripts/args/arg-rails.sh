#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, and its project on the container runtime.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman', 'kubernetes'],
                    help='The container runtime to build on: ddev (the default, or container.runtime of settings.yml), docker (Docker Compose), podman or kubernetes.')
parser.add_argument('--line',
                    dest='LINE',
                    default="8.1.4.1",
                    choices=['8.1.4.1', '8.0.5.2'],
                    help='The line of Rails: 8.1.4.1, the latest, or 8.0.5.2, the line before; both on Ruby 4.0.10. [default %(default)s]')
parser.add_argument('--production',
                    action='store_true',
                    default=False,
                    help="Run in production: assets precompiled, jobs in the server, the framework's sign-in rate limit of 10. [default: development, the rate limit raised to 500 for test suites]")
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help="Start the app (its first start makes it and installs its gems) and wait for its health check.")
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open its address in a browser when it is ready.')
ARGEOF
