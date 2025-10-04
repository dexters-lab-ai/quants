# Build stage
FROM node:20-alpine as build
WORKDIR /app

# Install dependencies
COPY package*.json ./
RUN npm ci

# Copy source
COPY . .

# Build the application
RUN npm run build

# Production stage
FROM node:20-alpine
WORKDIR /app

# Install production dependencies
COPY package*.json ./
RUN npm ci --only=production

# Copy built files
COPY --from=build /app/dist ./dist
COPY --from=build /app/server ./server
COPY --from=build /app/public ./public
COPY --from=build /app/ecosystem.config.cjs ./

# Copy environment files
COPY .env.production ./.env

# Expose the port
EXPOSE 3000

# Start the application
CMD ["npx", "pm2-runtime", "start", "ecosystem.config.cjs"]
