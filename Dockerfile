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

# Run the production build
RUN npm run build:prod

# ---- Production Stage ----
FROM node:22-alpine AS production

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

# Copy built files and configuration
COPY --from=build /app/dist ./dist
# Copy public directory if it exists, otherwise create an empty one
RUN if [ -d "/app/public" ]; then \
        cp -r /app/public ./public; \
    else \
        mkdir -p public; \
    fi
COPY --from=build /app/ecosystem.config.cjs ./

# Expose the port your application will run on

# Expose the port your application will run on.
EXPOSE 3000

# List the contents of the dist directory for debugging
RUN echo "Contents of /app/dist:" && ls -la /app/dist

# Start the application using the local pm2 executable
CMD ["npm", "run", "start:pm2"]