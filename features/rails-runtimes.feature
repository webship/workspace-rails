Feature: A Rails project on Docker Compose, Podman and Kubernetes
  The builder builds on DDEV by default, and with --runtime on Docker Compose, Podman or a Kubernetes cluster. A project
  built there has the row a DDEV project has: its state, its own address and the runtime's menu, and the app
  serves it from the official Ruby image.

  # Each scenario drives a real project of that runtime, built with cmd-rails-project.sh --runtime: the first running
  # one the workspace holds. Without one it is skipped, with the reason. In the plugin's CI the Docker Compose project is
  # the one the manifest's featuresSite builds: ci-rails.

  @needs-runtime-docker @needs-platform-rails
  Scenario: A Rails project built on Docker Compose runs at its own address, with the DOCKER menu
    Given I am on the folder of the "docker" site
     Then the row of the "docker" site should show "Running"
      And the row of the "docker" site should link to the address of its runtime
      And the address of the "docker" site should answer
      And the row of the "docker" site should carry the "DOCKER" menu and no DDEV menu

  # The app's sign-in page, answered without an account (its health check /up shows no text).
  @needs-runtime-docker @needs-platform-rails
  Scenario: Rails on Docker Compose shows its sign-in page
    Given I am on the folder of the "docker" site
     When I open "/session/new" on the "docker" site
     Then "body" should contain text "Forgot password?" within 30 seconds

  @needs-runtime-podman @needs-platform-rails
  Scenario: A Rails project built on Podman runs at its own address, with the PODMAN menu
    Given I am on the folder of the "podman" site
     Then the row of the "podman" site should show "Running"
      And the row of the "podman" site should link to the address of its runtime
      And the address of the "podman" site should answer
      And the row of the "podman" site should carry the "PODMAN" menu and no DDEV menu

  @needs-runtime-podman @needs-platform-rails
  Scenario: Rails on Podman shows its sign-in page
    Given I am on the folder of the "podman" site
     When I open "/session/new" on the "podman" site
     Then "body" should contain text "Forgot password?" within 30 seconds

  @needs-runtime-kubernetes @needs-platform-rails
  Scenario: A Rails project built on Kubernetes runs at the address of its node, with the K8S menu
    Given I am on the folder of the "kubernetes" site
     Then the row of the "kubernetes" site should show "Running"
      And the row of the "kubernetes" site should link to the address of its runtime
      And the address of the "kubernetes" site should answer
      And the row of the "kubernetes" site should carry the "K8S" menu and no DDEV menu

  @needs-runtime-kubernetes @needs-platform-rails
  Scenario: Rails on Kubernetes shows its sign-in page
    Given I am on the folder of the "kubernetes" site
     When I open "/session/new" on the "kubernetes" site
     Then "body" should contain text "Forgot password?" within 30 seconds
