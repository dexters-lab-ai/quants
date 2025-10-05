// Using ES Modules for better compatibility with Node.js ESM
import path from 'path';

export default {
  apps: [{
    name: "quants-cafe",
    cwd: "/app",
    script: "tsx",
    args: "dist/server/index.js",
    interpreter: "node",
    instances: 1,
    exec_mode: "fork",
    env: {
      NODE_ENV: "development",
      PORT: 3001,
      HOST: "0.0.0.0",
      NODE_OPTIONS: "--experimental-modules --import tsx"
    },
    env_production: {
      NODE_ENV: "production",
      PORT: 3001,
      HOST: "0.0.0.0",
      NODE_OPTIONS: "--experimental-modules --import tsx"
    },
    error_file: "./logs/error.log",
    out_file: "./logs/out.log",
    merge_logs: true,
    time: true,
    max_memory_restart: "1G",
    watch: false,
    ignore_watch: ["node_modules", "logs", ".git"],
    max_restarts: 10,
    min_uptime: "5s"
  }]
};
