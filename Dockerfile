# ---- Base Stage for Dependencies ----
FROM node:22-alpine AS deps

# Install OS-level dependencies
RUN apk add --no-cache \
    python3 \
    make \
    g++ \
    pkgconfig \
    udev \
    eudev-dev \
    libusb-dev \
    curl \
    git

WORKDIR /app

# Copy package files first to leverage Docker layer caching
COPY package*.json ./
COPY tsconfig*.json ./

# Install production dependencies only
RUN npm ci --only=production --legacy-peer-deps --ignore-scripts

# ---- Build Stage ----
FROM node:22-alpine AS build

WORKDIR /app

# Install build dependencies
RUN apk add --no-cache python3 make g++

# Copy package files and install all dependencies
COPY package*.json ./
COPY tsconfig*.json ./

# Install all dependencies including devDependencies
RUN npm ci --legacy-peer-deps

# Copy the rest of the application
COPY . .

# Build the application
RUN echo "🚀 Building application..." && \
    # Build the client
    npm run build:client || (echo "❌ Client build failed" && exit 1) && \
    # Build the server
    npm run build:server || (echo "❌ Server build failed" && exit 1) && \
    # Run postbuild steps
    npm run postbuild:server || (echo "❌ Postbuild failed" && exit 1) && \
    # Fix imports in compiled files
    npm run fix-imports || echo "⚠️  Fixing imports had issues but continuing..." && \
    # Create dist/server directory if it doesn't exist
    mkdir -p dist/server && \
    # Find and copy the server entry point
    if [ -f "dist/server/server/server.js" ]; then \
        echo "✅ Found server entry at dist/server/server/server.js" && \
        cp dist/server/server/server.js dist/server/index.js; \
    elif [ -f "dist/server/index.js" ]; then \
        echo "✅ Found server entry at dist/server/index.js"; \
    elif [ -f "dist/server/server.js" ]; then \
        echo "✅ Found server entry at dist/server/server.js" && \
        cp dist/server/server.js dist/server/index.js; \
    else \
        echo "❌ Error: Could not find server entry point" && \
        find dist -type f -name "*.js" | sort && \
        exit 1; \
    fi && \
    # Copy all necessary files
    echo "📂 Copying necessary files..." && \
    cp -r dist/server/server/* dist/server/ 2>/dev/null || : && \
    cp package*.json dist/server/ 2>/dev/null || : && \
    cp .env* dist/server/ 2>/dev/null || : && \
    cp ecosystem.config.cjs dist/server/ 2>/dev/null || : && \
    # Copy node_modules for production
    echo "📦 Copying node_modules..." && \
    cp -r node_modules dist/server/ && \
    # Fix any remaining .ts imports
    find dist/server -type f -name "*.js" -exec sed -i 's/\.ts['\"']/.js\x27/g' {} + && \
    # Verify final structure
    echo "📂 Final server directory structure:" && ls -la dist/server/ && \
    echo "✅ Build completed successfully"

# ---- Production Stage ----
FROM node:22-alpine

# Install runtime dependencies
RUN apk add --no-cache \
    libusb \
    udev \
    curl

WORKDIR /app

# Set production environment
ENV NODE_ENV=production
ENV PORT=3000

# Copy only the necessary files from build stage
COPY --from=build /app/dist ./dist

# Copy package.json for production dependencies
COPY --from=build /app/package*.json ./

# Install production dependencies only
RUN npm ci --only=production --legacy-peer-deps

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
        find . -type f -name "*.js" -exec sed -i 's/\.ts['\"']/.js\x27/g' {} +; \
    fi && \
    echo "✅ Build verified"

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Start the application using tsx for ESM support
CMD ["node", "--import", "tsx", "index.js"]