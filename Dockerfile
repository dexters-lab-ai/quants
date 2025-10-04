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
    curl \
    && npm install -g pm2

WORKDIR /app

# Copy package files and install only production dependencies
COPY --from=build /app/package*.json ./
RUN npm install --omit=dev --legacy-peer-deps --ignore-scripts

# Copy built files and configuration
COPY --from=build /app/dist ./dist
COPY --from=build /app/public ./public
COPY --from=build /app/server ./server
COPY --from=build /app/lib ./lib
COPY --from=build /app/ecosystem.config.mjs ./
COPY --from=build /app/tsconfig*.json ./

# Create logs directory and set permissions
RUN mkdir -p /app/logs && \
    chown -R node:node /app && \
    chmod -R 755 /app/dist /app/lib /app/logs

# Switch to non-root user
USER node

# Expose the port the app runs on
EXPOSE 3001

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --retries=3 CMD curl -f http://localhost:3001/api/health || exit 1

# Start the application using PM2 with ES modules support
CMD ["sh", "-c", "NODE_OPTIONS='--experimental-modules --loader tsx' ./node_modules/.bin/pm2-runtime start ecosystem.config.mjs --env production"]