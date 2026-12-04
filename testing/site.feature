# A first feature for a Rails project of the workspace, written by its plugin's testing setup: a user made for the
# scenario signs in, a note is made and destroyed after a confirm, a forged form is refused, and nothing is asked of
# another site. The step pack (@webship-js/rails-steps) has more: a password reset by mail, the cookies' flags, the
# development error page.
Feature: The project's Rails app
  A signed-in person keeps notes; the app refuses what it should.

  Background:
    Given the web application has a user "first-feature@example.com"
    And I am signed in to the web application as "first-feature@example.com"

  Scenario: A note is made, then destroyed after a confirm
    When I create a "note" in the web application with:
      | Title | The first feature's note |
    Then the web application should say "Note was successfully created."
    When I destroy the "note" "The first feature's note" in the web application and confirm
    Then the web application should not list the "note" "The first feature's note"
    And the web application should have sent no request outside its address

  Scenario: The app's guards
    Then the web application's health check should answer 200
    And the web application should refuse a "POST /notes" without its CSRF token
    And the web application's session cookies should be safe for its scheme
