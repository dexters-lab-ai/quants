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

# Verify the build output and set entry point
RUN echo "🔍 Verifying build..." && \
    if [ -f "/app/dist/server/server/index.mjs" ]; then \
        echo "✅ Build verified - Found entry point at /app/dist/server/server/index.mjs"; \
        echo "ENTRYPOINT=/app/dist/server/server/index.mjs" > /entrypoint.env; \
    elif [ -f "/app/dist/server/index.mjs" ]; then \
        echo "✅ Build verified - Found entry point at /app/dist/server/index.mjs"; \
        echo "ENTRYPOINT=/app/dist/server/index.mjs" > /entrypoint.env; \
    elif [ -f "/app/dist/server/index.js" ]; then \
        echo "✅ Build verified - Found entry point at /app/dist/server/index.js"; \
        echo "ENTRYPOINT=/app/dist/server/index.js" > /entrypoint.env; \
    else \
        echo "❌ Error: No entry point found in /app/dist/server"; \
        echo "Build output in /app/dist:"; \
        find /app/dist -type f; \
        exit 1; \
    fi && \
    echo "📋 Entry point set in /entrypoint.env"

# Set working directory to server directory
WORKDIR /app/dist/server/server

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Start the application using tsx for ESM support
CMD . /entrypoint.env && node --import tsx "$ENTRYPOINT"