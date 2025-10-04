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

# Install production and development dependencies
COPY --from=deps /app/package*.json ./
RUN npm install --legacy-peer-deps && \
    npm install -g typescript && \
    npm install --save-dev @types/express @types/node @types/lodash

# Create necessary directories
RUN mkdir -p dist/server public lib/types

# Copy necessary files for building server
COPY --from=build /app/tsconfig.server.json ./
COPY --from=build /app/tsconfig.json ./
COPY --from=build /app/server ./server/
COPY --from=build /app/lib ./lib/
COPY --from=build /app/package.json ./

# Create src/types directory for our type declarations
RUN mkdir -p src/types

# Debug: List build directory contents
RUN ls -la /app/dist/ && ls -la /app/dist/server/

# First, verify what's in the build stage's dist directory
RUN ls -la /app/dist/

# Copy built client files
COPY --from=build /app/dist/ ./dist/

# Install all required type definitions and build server files
RUN npm install --save-dev \
    typescript \
    @types/express \
    @types/node \
    @types/lodash \
    @types/cors \
    @types/ws && \
    # Create a simple declaration file for local modules
    mkdir -p /app/src/types && \
    echo 'declare module "*/lib/types/index.js";' > /app/src/types/declarations.d.ts && \
    echo 'declare module "*/lib/prompts.js";' >> /app/src/types/declarations.d.ts && \
    echo 'declare module "*/lib/presets/agents.js";' >> /app/src/types/declarations.d.ts && \
    # Build the server
    npx tsc -p tsconfig.server.json --skipLibCheck

# Verify server files were built correctly
RUN ls -la /app/dist/server/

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

# Verify final directory structure
RUN echo "Final dist directory:" && ls -la /app/dist/ && \
    echo -e "\nServer directory:" && ls -la /app/dist/server/ && \
    echo -e "\nCurrent directory:" && pwd && ls -la

# Start the application using PM2 with ESM support
CMD ["node", "--experimental-modules", "--es-module-specifier-resolution=node", "--no-warnings", "node_modules/pm2/bin/pm2-runtime", "start", "ecosystem.config.mjs"]