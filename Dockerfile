# ---- Build Stage ----
FROM node:22-alpine AS builder

WORKDIR /app

# Install build dependencies
RUN apk add --no-cache python3 make g++

# Copy package files and install all dependencies
COPY package*.json ./
COPY tsconfig*.json ./

# Install all dependencies including devDependencies
RUN npm ci --legacy-peer-deps

# Install TypeScript and required types with explicit paths
RUN npm install --save-dev typescript@5.3.3 @types/node@22.14.0 && \
    npm install -g typescript@5.3.3 && \
    npm link typescript && \
    echo "TypeScript version: $(tsc --version)" && \
    echo "Node types installed at: $(find /app/node_modules -name 'node' -type d | grep '@types/node')" && \
    ls -la /app/node_modules/@types/

# Copy the rest of the application
COPY . .

# Ensure the dist directory exists for the build
RUN mkdir -p dist/server

# Copy env.ts to the dist directory for the build
COPY server/env.ts dist/server/

# Build the application with detailed diagnostics
RUN npm run build:client && \
    echo "=== Starting TypeScript build ===" && \
    echo "Current directory: $(pwd)" && \
    echo "TypeScript version: $(npx tsc --version)" && \
    echo "Node types path: $(find /app/node_modules -name 'index.d.ts' | grep '@types/node' || echo 'Node types not found')" && \
    echo "TypeScript config: $(cat tsconfig.server.json)" && \
    npx tsc --project tsconfig.server.json --listFiles --traceResolution && \
    npx tsc --project tsconfig.server.json --diagnostics && \
    npm run postbuild:server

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
COPY --from=builder /app/public ./public

# Copy required configuration files
COPY --from=builder /app/ecosystem.config.cjs ./
COPY --from=builder /app/.env* ./

# Ensure env.ts is available in the server directory
COPY --from=builder /app/server/env.ts ./dist/server/

# Set working directory to server directory
WORKDIR /app/dist/server

# Verify the build
RUN echo "🔍 Verifying build..." && \
    if [ ! -f "index.js" ]; then \
        echo "❌ Error: No entry point found (index.js)"; \
        ls -la; \
        exit 1; \
    fi && \
    # Check for common import issues
    if grep -r "\.ts['\"]" .; then \
        echo "⚠️  Warning: Found .ts imports in the build output"; \
        # Fix remaining .ts imports as a fallback
        find . -type f -name "*.js" -exec sed -i 's/\.ts['\'"']/.js\x27/g' {} +; \
    fi && \
    echo "✅ Build verified"

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Start the application using tsx for ESM support
CMD ["node", "--import", "tsx", "index.js"]