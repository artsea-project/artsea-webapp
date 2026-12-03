FROM node:22-bookworm-slim

WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1

COPY package.json package-lock.json ./
# The production image also runs the existing TS admin CLI and Drizzle migrator.
RUN npm ci --include=dev

COPY --chown=node:node . .
RUN chown node:node /app
USER node

# Next loads the DB module while building, but it does not need a live database.
RUN DATABASE_URL=postgres://build:build@127.0.0.1:1/build \
    ARTSEA_PUBLIC_URL=https://artsea.example.invalid npm run build

ENV NODE_ENV=production
EXPOSE 3000
CMD ["sh", "scripts/deploy/start-app.sh"]
