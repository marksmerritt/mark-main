# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...

## Environment variables

| Variable | Purpose |
| --- | --- |
| `TRADING_JOURNAL_URL`, `TRADING_JOURNAL_TOKEN` | Trading Journal API endpoint and bearer token |
| `NOTES_API_URL`, `NOTES_API_TOKEN` | Notes API endpoint and bearer token |
| `BUDGET_API_URL`, `BUDGET_API_TOKEN` | Budget API endpoint and bearer token |
| `APP_USERNAME`, `APP_PASSWORD` | HTTP Basic credentials for the whole app. **Set `APP_PASSWORD` on any deployment that is reachable over a network** — the app has no other authentication, so without it every trade, note and budget is readable and writable by anyone who can reach it. `APP_USERNAME` defaults to `mark`. Public shared-note links (`/shared/:token`) stay accessible. |
