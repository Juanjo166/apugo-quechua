FROM node:24.19.0-bookworm-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=optional
COPY tsconfig*.json ./
COPY src ./src
COPY openapi.json ./openapi.json
RUN npm run build

FROM node:24.19.0-bookworm-slim AS runtime
ENV NODE_ENV=production
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --omit=optional && npm cache clean --force
COPY --from=build /app/dist ./dist
COPY --from=build /app/openapi.json ./openapi.json
COPY migrations ./migrations
COPY test/*.integration.mjs ./test/
COPY test/fixtures ./test/fixtures
USER node
EXPOSE 3000
CMD ["node", "dist/main.js"]
