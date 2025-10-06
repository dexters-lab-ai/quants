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

# Copy the rest of the application
COPY . .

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
    # Copy server files
    npm run copy:server || (echo "❌ copy:server script failed" && exit 1) && \
    # Ensure entry point exists
    npm run ensure-entrypoint || (echo "❌ Failed to create entry point" && exit 1) && \
    # Build types
    npm run build:types || (echo "❌ Type generation failed" && exit 1) && \
    # Verify the build
    npm run verify:build || (echo "❌ Build verification failed" && exit 1) && \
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

# Copy package files and install only production dependencies
COPY --from=deps /app/package*.json ./
COPY --from=deps /app/node_modules ./node_modules

# Copy built files from build stage
COPY --from=build /app/dist ./dist
COPY --from=build /app/ecosystem.config.cjs ./
COPY --from=build /app/tsconfig*.json ./

# Copy public directory if it exists
COPY --from=build /app/public ./public

# Create necessary directories
RUN mkdir -p /app/dist/server /app/public

# Verify the production build
RUN echo "🔍 Verifying production build..." && \
    # Check if entry point exists
    if [ ! -f "/app/dist/server/index.js" ]; then \
        echo "❌ Error: Server entry point not found in production image" && \
        echo "📂 Contents of /app/dist/server/:" && \
        ls -la /app/dist/server/ 2>/dev/null || echo "No files found"; \
        exit 1; \
    fi && \
    echo "✅ Production build verified"

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:${PORT}/health || exit 1

# Expose the port your application will run on
EXPOSE ${PORT}

# Start the application using PM2
CMD ["npm", "run", "start:pm2"]