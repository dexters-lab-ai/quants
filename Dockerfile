# ---- Base Stage for Dependencies ----
# Using Node.js 22 for better compatibility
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
COPY package*.json ./

# Install dependencies with legacy peer deps and ignore scripts
RUN npm install --legacy-peer-deps --ignore-scripts

# Install rollup for the correct platform
RUN npm install --legacy-peer-deps @rollup/rollup-linux-x64-musl

# Copy the rest of the application
COPY . .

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
    curl

WORKDIR /app

# Copy package files and install only production dependencies
COPY --from=deps /app/package*.json ./
RUN npm install --omit=dev --legacy-peer-deps --ignore-scripts tsx

# Copy built files from build stage
COPY --from=build /app/dist ./dist
COPY --from=build /app/public ./public
COPY --from=build /app/server ./server
COPY --from=build /app/lib ./lib
COPY --from=build /app/ecosystem.config.mjs ./

# Set proper permissions
RUN chown -R node:node /app && \
    chmod -R 755 /app/dist /app/lib

# Switch to non-root user
USER node

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:3000/health || exit 1

# Expose the port
EXPOSE 3000

# Start the application using PM2 with ESM support
CMD ["node", "--experimental-modules", "--es-module-specifier-resolution=node", "--no-warnings", "node_modules/pm2/bin/pm2-runtime", "start", "ecosystem.config.mjs"]