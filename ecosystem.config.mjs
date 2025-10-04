export default {
  apps: [{
    name: "quants-cafe",
    cwd: "/app",
    script: "tsx",
    args: "server/index.ts",
    interpreter: "node",
    instances: 1,
    exec_mode: "fork",
    env: {
      NODE_ENV: "development",
      PORT: 3001,
      HOST: "0.0.0.0",
      NODE_OPTIONS: "--loader tsx"
    },
    env_production: {
      NODE_ENV: "production",
      PORT: 3001,
      HOST: "0.0.0.0",
      NODE_OPTIONS: "--enable-source-maps"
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
