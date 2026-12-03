#!/bin/sh
set -eu

npm run db:migrate
exec ./node_modules/.bin/next start --hostname 0.0.0.0
