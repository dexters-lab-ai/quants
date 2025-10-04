# ---- Dependencies Stage ----
FROM node:20-alpine AS deps

# Install OS-level dependencies
RUN apk add --no-cache \
    python3 \
    make \
    g++ \
    pkgconfig

WORKDIR /app

# Copy package files first for better caching
COPY package*.json ./

# Install all dependencies including devDependencies
RUN npm install --legacy-peer-deps

# Force install rollup for the correct platform
RUN npm install --legacy-peer-deps @rollup/rollup-linux-x64-musl

# Copy the rest of the application
COPY . .

# ---- Build Stage ----
FROM deps AS build

WORKDIR /app

# Create public directory if it doesn't exist
RUN mkdir -p public

# Run the build
RUN npm run build

# ---- Production Stage ----
FROM node:20-alpine

ENV NODE_ENV=production

WORKDIR /app

# Install production dependencies only
COPY --from=deps /app/package*.json ./
RUN npm install --omit=dev --legacy-peer-deps

# Create necessary directories
RUN mkdir -p dist server public

# Debug: List build directory contents
RUN ls -la /app/dist/ && ls -la /app/dist/server/

# Copy built files from build stage
COPY --from=build /app/dist/ ./dist/

# Ensure the server directory exists
RUN mkdir -p ./dist/server

# Copy only the built server files (not the source files)
COPY --from=build /app/dist/server/ ./dist/server/

# Create public directory and copy contents without recursion
RUN mkdir -p ./public && \
    if [ -d "/app/public" ] && [ "$(ls -A /app/public/ 2>/dev/null)" ]; then \
      find /app/public/ -mindepth 1 -maxdepth 1 -exec cp -r {} ./public/ \; ; \
    fi

# Copy ecosystem config
COPY --from=build /app/ecosystem.config.mjs ./

# Debug: Verify server files were copied correctly
RUN ls -la /app/dist/server/

# Create a non-root user
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
RUN chown -R appuser:appgroup /app
USER appuser

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/health || exit 1

# Expose the port
EXPOSE 3000

# List the server directory for debugging
RUN ls -la /app/dist/ && ls -la /app/dist/server/

# Start the application using PM2 with ESM support
CMD ["node", "--experimental-modules", "--es-module-specifier-resolution=node", "--no-warnings", "node_modules/pm2/bin/pm2-runtime", "start", "ecosystem.config.mjs"]