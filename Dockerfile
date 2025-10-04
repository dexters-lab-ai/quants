# Build stage
FROM node:20-alpine as build
WORKDIR /app

# Install build dependencies
COPY package*.json ./
RUN npm ci --omit=optional

# Copy source and build
COPY . .
RUN npm run build

# Production stage
FROM node:20-alpine
WORKDIR /app

# Install production dependencies only
COPY package*.json ./
RUN npm ci --only=production --omit=optional

# Copy built files
COPY --from=build /app/dist ./dist
COPY --from=build /app/server ./server
COPY --from=build /app/public ./public
COPY --from=build /app/ecosystem.config.cjs ./

# Copy environment files
COPY .env.production ./.env

# Create a non-root user
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
RUN chown -R appuser:appgroup /app
USER appuser

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/health || exit 1

# Expose the port
EXPOSE 3000

# Start the application
CMD ["npx", "pm2-runtime", "start", "ecosystem.config.cjs"]