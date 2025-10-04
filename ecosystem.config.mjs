export default {
  apps: [{
    name: "quants-cafe",
    cwd: "/app",
    script: "tsx",
    args: "server/index.ts",
    instances: 1, // Start with 1 instance to debug
    exec_mode: "fork", // Use fork mode for better debugging
    env: {
      NODE_ENV: "development",
      PORT: 3001, // Ensure this matches your server's port
      HOST: "0.0.0.0"
    },
    env_production: {
      NODE_ENV: "production",
      PORT: 3001, // Ensure this matches your server's port
      HOST: "0.0.0.0"
    },
    error_file: "./logs/error.log",
    out_file: "./logs/out.log",
    merge_logs: true,
    time: true,
    max_memory_restart: "1G",
    watch: false,
    interpreter: "node",
    interpreter_args: "--loader tsx",
    ignore_watch: ["node_modules", "logs", ".git"],
    max_restarts: 10,
    min_uptime: "5s"
  }]
};
