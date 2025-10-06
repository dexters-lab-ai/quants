# ---- Base Stage for Dependencies ----
# Using Node.js 22 for better compatibility
ARG CACHEBUST=1
FROM node:22-alpine AS deps

# Install OS-level dependencies including USB and build tools
RUN apk add --no-cache \
    python3 \
    make \
    g++ \
    pkgconfig \
    udev \
    eudev-dev \
    libusb-dev \
    curl

WORKDIR /app

# Copy package files first to leverage Docker layer caching
# The .dockerignore file should exclude node_modules and other unnecessary files
COPY package*.json ./
COPY .npmrc* ./

# Install dependencies with legacy peer deps and ignore scripts
# Install all dependencies in a single layer for better caching
RUN npm install --legacy-peer-deps --ignore-scripts \
    && npm install --legacy-peer-deps @rollup/rollup-linux-x64-musl

# Copy the rest of the application (excluding files in .dockerignore)
COPY . .

# Create a version file for cache busting
RUN date > /tmp/build_date.txt

# ---- Build Stage ----
FROM deps AS build

WORKDIR /app

# Create necessary directories
RUN mkdir -p public dist/lib

# Run the production build
RUN npm run build

# ---- Production Stage ----
FROM node:22-alpine

ENV NODE_ENV=production

# Install only necessary runtime dependencies
RUN apk add --no-cache \
    libusb \
    udev \
    curl \
    && npm install -g pm2

WORKDIR /app

# Copy package files and install only production dependencies
COPY --from=build /app/package*.json ./
RUN npm install --omit=dev --legacy-peer-deps --ignore-scripts

# Copy built files and configuration
COPY --from=build /app/dist ./dist
COPY --from=build /app/public ./public
COPY --from=build /app/ecosystem.config.mjs ./

# Switch to non-root user
USER node

# Expose the port the app runs on
EXPOSE 3001

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --retries=3 CMD curl -f http://localhost:3001/api/health || exit 1

# Start the application using PM2
CMD ["sh", "-c", "./node_modules/.bin/pm2-runtime start ecosystem.config.mjs --env production"]
