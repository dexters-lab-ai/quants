# ---- Build Stage ----
FROM node:22-alpine AS builder

WORKDIR /app

# Install build dependencies
RUN apk add --no-cache python3 make g++

# Copy package files and install all dependencies
COPY package*.json ./
COPY tsconfig*.json ./

# Install dependencies and development tools
RUN npm install -g typescript@5.3.3 && \
    npm install --save-dev @types/node@22.14.0 && \
    npm ci --legacy-peer-deps

# Copy the rest of the application
COPY . .

# Build the application
RUN echo "Building client..." && \
    npm run build:client

# Build server separately to handle any specific requirements
RUN echo "Building server..." && \
    npm run build:server && \
    npm run postbuild:server

# Fix file extensions and imports using our script
RUN chmod +x scripts/fix-imports.sh && \
    ./scripts/fix-imports.sh

# ---- Production Stage ----
FROM node:22-alpine

# Install runtime dependencies
RUN apk add --no-cache libusb udev curl

WORKDIR /app

# Set production environment
ENV NODE_ENV=production
ENV PORT=3001

# Copy package files and install only production dependencies
COPY package*.json ./
RUN npm ci --only=production --legacy-peer-deps

# Copy built files from builder
COPY --from=builder /app/dist ./dist
# Only copy public directory if it exists
RUN if [ -d "/app/public" ]; then \
      mkdir -p public && \
      cp -r /app/public/. ./public; \
    else \
      echo "No public directory found, skipping copy"; \
    fi
COPY --from=builder /app/ecosystem.config.cjs ./
COPY --from=builder /app/.env* ./

COPY --from=builder /app/server/env.ts ./dist/server/

# Verify the build output and show file contents for debugging
RUN echo "🔍 Verifying build..." && \
    if [ -f "/app/dist/server/server/index.mjs" ]; then \
        echo "✅ Found entry point at /app/dist/server/server/index.mjs"; \
        echo "📄 First 10 lines of entry point:"; \
        head -n 10 /app/dist/server/server/index.mjs || true; \
        echo "..."; \
        ENTRYPOINT="/app/dist/server/server/index.mjs"; \
    elif [ -f "/app/dist/server/index.mjs" ]; then \
        echo "✅ Found entry point at /app/dist/server/index.mjs"; \
        echo "📄 First 10 lines of entry point:"; \
        head -n 10 /app/dist/server/index.mjs || true; \
        echo "..."; \
        ENTRYPOINT="/app/dist/server/index.mjs"; \
    else \
        echo "❌ Error: No entry point found in /app/dist/server"; \
        echo "Build output in /app/dist:"; \
        find /app/dist -type f; \
        exit 1; \
    fi && \
    echo "📋 Will use entry point: $ENTRYPOINT"

# Set working directory to the app root
WORKDIR /app

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Create a startup script with debug info
RUN echo '#!/bin/sh\
  echo "🔍 Debug Info:"\
  echo "  - Current directory: $(pwd)"\
  echo "  - Entry point: $ENTRYPOINT"\
  echo "  - Directory contents:"\
  ls -la "$(dirname "$ENTRYPOINT")" 2>/dev/null || echo "    Directory not found"\
  echo "  - Node version: $(node --version)"\
  echo "  - NPM version: $(npm --version)"\
  echo "  - Environment variables:"\
  printenv | grep -v "PASSWORD\|SECRET\|TOKEN\|KEY" | sort | sed "s/^/    /"\
  echo "  - First 20 lines of entry point:"\
  if [ -f "$ENTRYPOINT" ]; then\
    head -n 20 "$ENTRYPOINT"\
  else\
    echo "    Could not read entry point file"\
  fi\
  echo ""\
  echo "🚀 Starting application..."\
  exec node --no-warnings "$ENTRYPOINT"\
' > /app/startup.sh && \
  chmod +x /app/startup.sh

# Start the application
CMD ["/app/startup.sh"]