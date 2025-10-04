# Build stage
FROM node:20-slim as build
WORKDIR /app

# Install build dependencies including Python and build tools
RUN apt-get update && apt-get install -y python3 make g++

# Install dependencies
COPY package*.json ./
RUN npm ci --omit=optional

# Copy source and build
COPY . .
RUN npm run build

# Production stage
FROM node:20-slim
WORKDIR /app

# Install production dependencies only
COPY package*.json ./
RUN npm ci --only=production --omit=optional && \
    # Clean up npm cache
    npm cache clean --force && \
    # Remove package files to reduce image size
    rm -rf /root/.npm /tmp/* /var/lib/apt/lists/*

# Copy built files
COPY --from=build /app/dist ./dist
COPY --from=build /app/server ./server
COPY --from=build /app/public ./public
COPY --from=build /app/ecosystem.config.cjs ./

# Copy environment files
COPY .env.production ./.env

# Create a non-root user
RUN groupadd -r appgroup && useradd -r -g appgroup appuser && \
    # Clean up apt cache
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Set ownership and switch to non-root user
RUN chown -R appuser:appgroup /app
USER appuser

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/health || exit 1

# Expose the port
EXPOSE 3000

# Start the application
CMD ["npx", "pm2-runtime", "start", "ecosystem.config.cjs"]