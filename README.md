# trunk.cocoapods.org

[![CI](https://github.com/CocoaPods/trunk.cocoapods.org/actions/workflows/ci.yml/badge.svg)](https://github.com/CocoaPods/trunk.cocoapods.org/actions/workflows/ci.yml)

Available under the MIT license.

CocoaPods Trunk became read-only on December 2nd 2026, see the
[read-only plan](https://blog.cocoapods.org/CocoaPods-Specs-Repo/). This app now only serves what
is already on Trunk. It accepts no new Podspecs, no deprecations or deletions, no owner changes and
no sessions, and it sends no email or webhooks.

## What it serves

| Request                                     | Response                                                 |
| ------------------------------------------- | -------------------------------------------------------- |
| `GET /api/v1/pods/:name`                    | Published versions and owners, for `pod trunk info`      |
| `GET /api/v1/pods/:name/versions/:version`  | Log messages and the URL of the spec                     |
| `GET /api/v1/pods/:name/specs/latest`       | Redirect to the newest spec on GitHub                    |
| `GET /api/v1/pods/:name/specs/:version`     | Redirect to that version's spec on GitHub                |
| `GET /api/v1/owners/:email`                 | The owner and their pods                                 |
| `GET /.well-known/acme-challenge/:token`    | The ACME key from the environment, for Let's Encrypt     |
| `GET /`                                     | Redirect to the read-only announcement                   |

Any request that isn't a `GET` or `HEAD`, and anything under `/api/v1/sessions`, gets a `403` with
a JSON `error` explaining that Trunk is read-only. `pod trunk push`, `register`, `me`, `add-owner`,
`remove-owner`, `deprecate` and `delete` all print that message.

## How it stays read-only

- [`app/read_only.rb`](app/read_only.rb) wraps the whole app and refuses every method but `GET` and
  `HEAD` before a request reaches a controller. It hides any body sent with a `GET`, and adds a
  strict Content-Security-Policy and related headers to every response. Puma refuses bodies over
  100 KB outright.
- Every database connection starts with `SET SESSION CHARACTERISTICS AS TRANSACTION READ ONLY`
  and a 15 second statement timeout (see [`config/init.rb`](config/init.rb)), so Postgres refuses
  an `INSERT`, `UPDATE` or `DELETE` even if one finds its way back into the code. The test suite,
  the seeds and one-off console sessions opt out with `TRUNK_DB_ALLOW_WRITES=true`. Never set it on
  the web dynos. This is a guard rail rather than a boundary, a database role that can only
  `SELECT` is the stronger version.
- The app makes no outgoing HTTP requests and holds no credentials for GitHub, email or Slack.

To change data by hand, for example after landing a critical security fix in the Specs repo
directly, open a console that is allowed to write:

    $ heroku run --env "TRUNK_DB_ALLOW_WRITES=true" rake console

## Development

1.  Install PostgreSQL. (On macOS you can use the [Postgres App](https://postgresapp.com).)

2.  Install the dependencies:

        $ rake bootstrap

3.  Create the databases and run the migrations, which live in
    [CocoaPods/Humus](https://github.com/CocoaPods/Humus):

        $ rake db:create RACK_ENV=development
        $ rake db:create RACK_ENV=test
        $ cd ../Humus && RACK_ENV=test bundle exec rake db:migrate

4.  Seed a few pods into the development database, and start the server on
    http://localhost:4567:

        $ rake db:seed
        $ rake serve

5.  Run the specs and RuboCop:

        $ rake spec

## Environment variables

- `RACK_ENV`: `test`, `development` or `production`.
- `DATABASE_URL`: The PostgreSQL database.
- `GH_REPO`: The repo specs are served from, defaults to `CocoaPods/Specs`.
- `MASTER_SOURCE_METADATA`: The CocoaPods source metadata (YAML), used to find where a spec lives
  in the sharded repo.
- `HOURLY_RATE_LIMIT`, `RATE_LIMIT_MEMCACHE_HOSTS`, `RATE_LIMIT_MEMCACHE_USERNAME`,
  `RATE_LIMIT_MEMCACHE_PASSWORD`: Rate limiting of every request per IP address, outside of
  development.
- `NEW_RELIC_*`: Error reporting.
- `TRUNK_APP_LOG_TO_STDOUT`: Log to stdout instead of `log/$RACK_ENV.log`.
- `TRUNK_DB_ALLOW_WRITES`: Lets the database connection write. Only for the specs, seeds and
  one-off consoles.

### Security Issues

Email: `info` `@` `cocoapods.org`
