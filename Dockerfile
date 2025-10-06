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
    curl \
    git

WORKDIR /app

# Copy package files first to leverage Docker layer caching
COPY package*.json ./

# Install dependencies with legacy peer deps and ignore scripts
RUN npm install --legacy-peer-deps --ignore-scripts

# Install rollup for the correct platform
RUN npm install --legacy-peer-deps @rollup/rollup-linux-x64-musl

# Create public directory if it doesn't exist
RUN mkdir -p public

# Copy the rest of the application
COPY . .

# ---- Build Stage ----
FROM deps AS build

WORKDIR /app

RUN npm install -g typescript tsx

# Copy package files and install dev dependencies
COPY package*.json ./
RUN npm install --legacy-peer-deps

# Copy the rest of the application
COPY . .

# Build the application
RUN echo "Building application..." && \
    # First build the client
    npm run build:client || (echo "Client build failed" && exit 1) && \
    # Create dist directory if it doesn't exist
    mkdir -p dist/server && \
    # Copy server files for tsx to run directly
    echo "Copying server files..." && \
    cp -r server/* dist/server/ 2>/dev/null || : && \
    # Copy non-TS files
    echo "Running copy:server..." && \
    npm run copy:server || (echo "copy:server script failed" && exit 1) && \
    # Build types with more verbose output
    echo "Building TypeScript types..." && \
    npx tsc --noEmit --skipLibCheck --pretty --project tsconfig.server.json || (echo "TypeScript type checking failed" && exit 1) && \
    # Verify the build
    echo "Verifying server build..." && \
    echo "Contents of dist/server/:" && \
    find dist/server/ -type f -exec ls -la {} \; 2>/dev/null || echo "No files found in dist/server" && \
    if [ ! -f "dist/server/index.ts" ] && [ ! -f "dist/server/index.js" ]; then \
        echo "Error: Server entry point not found after build" && \
        echo "Searching for entry points..." && \
        find dist/ -type f -name "*.ts" -o -name "*.js" | sort && \
        exit 1; \
    fi && \
    echo "Build verification complete"

# Verify build output
RUN echo "Build completed. Contents of /app/dist:" && ls -la /app/dist/ && \
    echo "Contents of /app/dist/server:" && ls -la /app/dist/server/ 2>/dev/null || (echo "No server directory found" && mkdir -p /app/dist/server)

# Ensure the server entry point exists
RUN if [ ! -f "/app/dist/server/index.js" ]; then \
        echo "Error: Server entry point not found" && \
        echo "Files in /app/dist/server/:" && \
        ls -la /app/dist/server/ 2>/dev/null || echo "No files found"; \
        exit 1; \
    fi

# ---- Production Stage ----
FROM node:22-alpine AS production
RUN apk add --no-cache \
    libusb \
    udev \
    curl

WORKDIR /app

# Copy package files and install only production dependencies
COPY --from=deps /app/package*.json ./
RUN npm install --omit=dev --legacy-peer-deps --ignore-scripts tsx

# Create necessary directories
RUN mkdir -p /app/dist/server /app/public

# Copy built files from build stage
COPY --from=build /app/dist/ /app/dist/
COPY --from=build /app/ecosystem.config.cjs /app/
COPY --from=build /app/tsconfig.json /app/
COPY --from=build /app/tsconfig.server.json /app/

# Install tsx for production
RUN npm install -g tsx

# Verify the files were copied
RUN echo "Verifying production build..." && \
    echo "Contents of /app/dist/server:" && \
    ls -la /app/dist/server/ && \
    if [ ! -f "/app/dist/server/index.ts" ] && [ ! -f "/app/dist/server/index.js" ]; then \
        echo "Error: Server entry point not found in production image" && \
        echo "Searching for entry points..." && \
        (find /app/dist -name "*.ts" | grep -i "index" || find /app/dist -name "*.js" | grep -i "index" || echo "No entry points found"); \
        exit 1; \
    fi

# Copy public directory if it exists, otherwise create an empty one
RUN if [ -d "/app/public" ]; then \
      cp -r /app/public ./public; \
    else \
      mkdir -p public; \
    fi

# Expose the port your application will run on
EXPOSE 3000

# List the contents of the dist directory for debugging
RUN echo "Contents of /app/dist:" && ls -la /app/dist

# Start the application using PM2
CMD ["npm", "run", "start:pm2"]