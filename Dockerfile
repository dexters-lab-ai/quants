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
    # Create dist/server directory if it doesn't exist
    mkdir -p dist/server && \
    # Ensure server files are in the right place
    if [ -d "dist/server" ]; then \
        echo "✅ Server files found in dist/server"; \
    else \
        echo "❌ Server files not found in dist/server"; \
        ls -la dist/; \
        exit 1; \
    fi && \
    # Create index.js from server.js if it doesn't exist
    if [ ! -f "dist/server/index.js" ] && [ -f "dist/server/server.js" ]; then \
        cp dist/server/server.js dist/server/index.js && \
        echo "✅ Created index.js from server.js"; \
    fi && \
    # Verify index.js exists
    if [ ! -f "dist/server/index.js" ]; then \
        echo "❌ Error: No entry point found (index.js or server.js) in dist/server"; \
        ls -la dist/server/; \
        exit 1; \n    fi && \
    # Copy necessary files
    cp package*.json dist/server/ 2>/dev/null || : && \
    cp .env* dist/server/ 2>/dev/null || : && \
    cp ecosystem.config.cjs dist/server/ 2>/dev/null || : && \
    # Copy node_modules for production
    cp -r node_modules dist/server/ && \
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

# Set working directory to server directory
WORKDIR /app/dist/server

# Verify the build
RUN echo "🔍 Verifying build..." && \
    if [ ! -f "index.js" ]; then \
        echo "❌ Error: No entry point found (index.js)"; \
        ls -la; \
        exit 1; \
    fi && \
    echo "✅ Build verified"

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Start the application using tsx for ESM support
CMD ["node", "--import", "tsx", "index.js"]