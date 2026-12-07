# build
# FROM node:23.6-alpine3.20 AS build
# RUN mkdir -p /build
# WORKDIR /build

# ADD package.json /build/package.json
# ADD package-lock.json /build/package-lock.json
# RUN npm ci
# ADD . /build
# RUN npm run build

# # release
# FROM nginx:1.27.3-alpine AS release
# # Replace the default config
# ADD mustachebash.conf /etc/nginx/conf.d/default.conf
# COPY apple-developer-merchantid-domain-association /etc/nginx/apple-developer-merchantid-domain-association
# COPY --from=build /build/dist /static
# WORKDIR /static

# Base
FROM node:24.12-alpine3.23 AS base
RUN mkdir -p /build
WORKDIR /build
COPY package.json package-lock.json ./

# Build dependencies
FROM base AS build-deps
# https://docs.docker.com/build/guide/mounts/
RUN --mount=type=cache,target=/root/.npm \
	npm ci

FROM build-deps AS build-source
COPY astro.config.mjs tsconfig.json types.d.ts .env.production ./
COPY src ./src
COPY public ./public

FROM build-source AS build
RUN npm run build

FROM build-source AS staging-build
RUN STAGE_PREVIEW=true npm run build

FROM nginx:1.27.3-alpine AS staging
COPY .do/nginx-staging.conf /etc/nginx/conf.d/default.conf
COPY --chmod=755 .do/40-staging-auth.sh /docker-entrypoint.d/40-staging-auth.sh
COPY --from=staging-build /build/dist /static
WORKDIR /static

# release
FROM nginx:1.27.3-alpine AS release
# Replace the default config
ADD mustachebash.conf /etc/nginx/conf.d/default.conf
COPY apple-developer-merchantid-domain-association /etc/nginx/apple-developer-merchantid-domain-association
COPY --from=build /build/dist /static
WORKDIR /static
